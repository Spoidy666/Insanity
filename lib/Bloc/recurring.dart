import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../Database/database_helper.dart';
import '../Database/loan_store.dart';
import '../Database/recurring_store.dart';
import '../Database/savings_store.dart';
import '../Model/savings.dart';
import 'transactions/transaction_bloc.dart';
import 'transactions/transaction_event.dart';
import 'savings_cubit.dart';

const reminders = MethodChannel('insanity/reminders');
final scheduleRevision = ValueNotifier(0);
final smsRevision = ValueNotifier(0);
final jobWarning = ValueNotifier<String?>(null);
RecurringStore get recurring => RecurringStore(ledgerDatabase);

Future<void> configureJob() async {
  if (!Platform.isAndroid) return;
  try {
    final enabled =
        (await recurring.options())['enabled'] == 1 ||
        (await ledgerDatabase.rawQuery(
          'SELECT 1 FROM schedules WHERE paused=0 LIMIT 1',
        )).isNotEmpty;
    await reminders.invokeMethod<void>('schedule', enabled);
    jobWarning.value = null;
  } catch (_) {
    jobWarning.value =
        'Background scheduling unavailable. Checks will run when you open Insanity.';
  }
}

// Keep just the latest overdue item per series so catch-up does not
// flood the notification shade. The full queue remains on the timeline.
Iterable<RowData> remindersDue(
  List<RowData> timeline,
  DateTime today,
  int lead,
) {
  final selected = <String, RowData>{};
  for (final row in timeline) {
    final days = daysBetween(today, DateTime.parse(row['due'] as String));
    final pending = row['state'] != 'upcoming';
    if (days > lead || (!pending && days <= 0)) continue;
    final key = "${row['id']}/$pending";
    final current = selected[key];
    if (current == null ||
        (pending &&
            (row['due'] as String).compareTo(current['due'] as String) > 0))
      selected[key] = row;
  }
  return selected.values;
}

Future<void> checkAlerts() async {
  if (!Platform.isAndroid) return;
  final settings = await recurring.options();
  if (settings['enabled'] != 1 ||
      await reminders.invokeMethod<bool>('allowed') != true)
    return;
  final now = DateTime.now(),
      today = dayOnly(now),
      lead = settings['lead'] ?? 1;
  final stamp = iso(today);
  final overview = await SavingsStore(ledgerDatabase).overview();
  Future<void> send(
    String option,
    String key,
    String marker,
    String title,
    String body,
  ) async {
    if (settings[option] == 0) return;
    final inserted = await ledgerDatabase.rawUpdate(
      'INSERT OR IGNORE INTO alert_log(key,sent) VALUES(?,?)',
      ['$key/$marker', stamp],
    );
    if (inserted == 0) return;
    try {
      if (await reminders.invokeMethod<bool>('notify', {
            'key': key,
            'title': title,
            'body': body,
          }) ==
          true)
        return;
    } catch (e) {
      debugPrint("Notification unavailable: $e");
    }
    await ledgerDatabase.delete(
      'alert_log',
      where: 'key=?',
      whereArgs: ['$key/$marker'],
    );
  }

  for (final loan in await LoanStore(ledgerDatabase).all()) {
    final due = loan.nextDue;
    if (loan.row['remind'] != 1 ||
        due == null ||
        daysBetween(today, due) > lead)
      continue;
    await send(
      'loans',
      'loan/${loan.id}',
      iso(due),
      loan.lent ? 'Repayment expected' : 'Repayment due',
      'Check Debts & Loans for the payment due ${iso(due)}.',
    );
  }
  for (final row in remindersDue(await recurring.timeline(), today, lead)) {
    final pending = row['state'] != 'upcoming';
    await send(
      'payments',
      'rule/${row['id']}/$pending',
      '${row['due']}/$pending',
      pending ? 'Recurring entry needs review' : 'Upcoming recurring entry',
      pending
          ? 'Open Recurring to record or skip this entry.'
          : 'Scheduled for ${row['due']}.',
    );
  }
  if (lead == 0) {
    final posted = await ledgerDatabase.rawQuery(
      "SELECT schedule FROM occurrences JOIN schedules ON schedules.id=occurrences.schedule WHERE state='posted' AND automatic=1 AND due=?",
      [stamp],
    );
    for (final row in posted) {
      await send(
        'payments',
        "rule/${row['schedule']}/false",
        "$stamp/false",
        'Recurring entry recorded',
        'An automatic entry was added to your ledger.',
      );
    }
  }
  for (final g in overview.goals) {
    if (g.status == GoalStatus.archived) continue;
    if (g.reached || g.status == GoalStatus.completed) {
      await send(
        'completed',
        'done/${g.id}',
        'once',
        'Savings goal reached!',
        'You did it. Open Savings to see your progress.',
      );
      continue;
    }
    final plan = overview.plan(g);
    if (plan == null) continue;
    final left = daysBetween(today, plan.due);
    if (left >= 0 && left <= lead)
      await send(
        'savings',
        'goal/${g.id}',
        iso(plan.due),
        'Savings contribution due',
        'Your next contribution is due on ${iso(plan.due)}.',
      );
    final i = g.period(today);
    if (left < 0) {
      await send(
        'missed',
        'miss/${g.id}',
        iso(plan.due),
        'Savings deadline passed',
        'Review the remaining amount in Savings.',
      );
    } else if (i > 0) {
      final rows = await ledgerDatabase.rawQuery(
        'SELECT COALESCE(SUM(amount),0) net FROM savings_entries WHERE goal=? AND at>=? AND at<? AND initial=0',
        [
          g.id,
          g.boundary(i - 1).millisecondsSinceEpoch,
          g.boundary(i).millisecondsSinceEpoch,
        ],
      );
      final net = rows.single['net'] as int;
      final before = g.saved - (overview.periodNet[g.id] ?? 0) - net;
      final required =
          g.installment ??
          ((g.target! - before) / (g.period(g.deadline!) - i + 2)).ceil();
      if (net < required)
        await send(
          'missed',
          'miss/${g.id}',
          iso(g.due(i - 1)),
          'Missed savings contribution',
          'Your previous period was short. Review your updated plan.',
        );
    }
  }
  if (overview.total - overview.reserved < (settings['threshold'] ?? 0))
    await send(
      'low',
      'low',
      stamp,
      'Available balance is low',
      'Your spendable balance is below your alert threshold.',
    );
  await ledgerDatabase.delete(
    'alert_log',
    where: "sent<? AND key NOT LIKE 'done/%'",
    whereArgs: [iso(DateTime(today.year, today.month, today.day - 90))],
  );
}

class ScheduleRunner extends StatefulWidget {
  final Widget child;
  const ScheduleRunner({super.key, required this.child});
  @override
  State<ScheduleRunner> createState() => _ScheduleRunnerState();
}

class _ScheduleRunnerState extends State<ScheduleRunner>
    with WidgetsBindingObserver {
  Timer? midnight, alerts;
  bool running = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    reminders.setMethodCallHandler((call) async {
      if (call.method == 'smsChanged' && mounted) {
        smsRevision.value++;
        context.read<TransactionBloc>().add(const LoadTransactions());
      }
      if (call.method == 'refresh' && mounted) {
        context.read<TransactionBloc>().add(const LoadTransactions());
        scheduleRevision.value++;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) run();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) run();
  }

  Future<void> run() async {
    if (running) return;
    running = true;
    final now = DateTime.now();
    midnight?.cancel();
    midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      run,
    );
    try {
      await configureJob();
      final posted = await recurring.process(now);
      if (!mounted) return;
      if (posted > 0)
        context.read<TransactionBloc>().add(const LoadTransactions());
      scheduleRevision.value++;
      await checkAlerts();
    } catch (e) {
      jobWarning.value =
          'Scheduled check interrupted. Pull down in Recurring to retry.';
      debugPrint('Schedule check failed: $e');
    } finally {
      running = false;
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<SavingsCubit, Future<Overview>>(
        listener: (_, state) {
          alerts?.cancel();
          alerts = Timer(const Duration(seconds: 1), () async {
            try {
              await checkAlerts();
            } catch (e) {
              debugPrint('Alert check failed: $e');
            }
          });
        },
        child: widget.child,
      );
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    reminders.setMethodCallHandler(null);
    midnight?.cancel();
    alerts?.cancel();
    super.dispose();
  }
}
