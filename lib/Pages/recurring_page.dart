import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../Bloc/recurring.dart';
import '../Bloc/Settings/customization.dart';
import '../Bloc/currency/currency_cubit.dart';
import '../Bloc/transactions/transaction_bloc.dart';
import '../Bloc/transactions/transaction__event.dart';
import '../Database/database_helper.dart';
import '../Database/recurring_store.dart';
import '../Model/savings.dart';
import '../Theme/app_type.dart';
import '../Theme/motion.dart';
import '../Theme/theme.dart';
import '../Widgets/Custom/custom_button_one.dart';
import '../Widgets/Custom/custom_date_picker.dart';
import '../Widgets/Custom/custom_text_field.dart';
import '../Widgets/Custom/custom_toggle.dart';
import '../Widgets/Custom/settings_panel.dart';
import '../Widgets/Custom/choice_sheet.dart';
import '../Widgets/Transaction/release_sheet.dart';

final _date = DateFormat('d MMM yyyy');
void _error(BuildContext c, Object e) {
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(
      SnackBar(
        content: Text(
          e is MoneyError
              ? e.message
              : 'Could not complete this action. Please try again.',
        ),
      ),
    );
  }
}

Future<void> _sync(BuildContext context, {bool changed = false}) async {
  final ledger = context.read<TransactionBloc>();
  await configureJob();
  final count = await recurring.process(DateTime.now());
  if ((count > 0 || changed) && !ledger.isClosed) {
    ledger.add(const LoadTransactions());
  }
  scheduleRevision.value++;
  try {
    await checkAlerts();
  } catch (_) {
    jobWarning.value = 'Check notification access in Settings.';
  }
}

Future<void> showSchedule(BuildContext context) async {
  late final List<Map<String, Object?>> cats;
  try {
    cats = await getAllCategories();
  } catch (e) {
    if (context.mounted) _error(context, e);
    return;
  }
  if (!context.mounted) return;
  if (cats.isEmpty) {
    _error(
      context,
      const MoneyError('Create a category before adding a schedule.'),
    );
    return;
  }
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: Motion.sheet(context),
    builder: (_) => NewScheduleSheet({
      for (final r in cats) r['id'] as String: r['name'] as String,
    }),
  );
  if (saved == true && context.mounted) {
    try {
      await _sync(context);
    } catch (e) {
      if (context.mounted) _error(context, e);
    }
  }
}

class NewScheduleSheet extends StatefulWidget {
  final Map<String, String> categories;
  const NewScheduleSheet(this.categories, {super.key});
  @override
  State<NewScheduleSheet> createState() => _NewScheduleState();
}

class _NewScheduleState extends State<NewScheduleSheet> {
  final title = TextEditingController(),
      amount = TextEditingController(),
      step = TextEditingController(text: '1');
  String type = 'expense', method = 'cash', unit = 'month';
  String? account, category, error;
  DateTime start = dayOnly(DateTime.now());
  bool auto = false, busy = false;
  @override
  void dispose() {
    title.dispose();
    amount.dispose();
    step.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final every = int.tryParse(step.text) ?? 0;
      if (every < 1 || every > 365) {
        throw const MoneyError('Use an interval between 1 and 365.');
      }
      if (category == null) throw const MoneyError('Select a category.');
      await recurring.add({
        'title': title.text.trim(),
        'amount': parseMoney(amount.text) ?? 0,
        'step': every,
        'unit': unit,
        'start': iso(start),
        'method': method,
        'type': type,
        'category': category,
        'account': account ?? defaultAccount(method),
        'automatic': auto ? 1 : 0,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is MoneyError ? e.message : 'Could not save the schedule.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget choice(
      String label,
      String? value,
      Map<String, String> items,
      ValueChanged<String> change,
    ) => ChoiceField<String>(
      title: label,
      value: value,
      choices: items,
      onChanged: (v) => setState(() => change(v)),
    );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          const Text('New recurring entry', style: AppType.pageTitle),
          CustomTextField(
            controller: title,
            label: 'Name',
            keyType: TextInputType.text,
          ),
          CustomTextField(
            controller: amount,
            label: 'Amount',
            keyType: const TextInputType.numberWithOptions(decimal: true),
          ),
          choice('Type', type, {
            'expense': 'Expense',
            'income': 'Income',
          }, (v) => type = v),
          choice(
            'Account',
            account ?? defaultAccount(method),
            activeAccounts,
            (v) => account = v,
          ),
          choice('Payment method', method, {
            'cash': 'Cash',
            'upi': 'UPI',
            'card': 'Card',
          }, (v) => method = v),
          choice('Category', category, widget.categories, (v) => category = v),
          SettingsRow(
            title: 'First date',
            icon: Icons.calendar_today_outlined,
            value: _date.format(start),
            onTap: () async {
              final d = await pickScheduleStart(context, start);
              if (mounted && d != null) setState(() => start = d);
            },
          ),
          Row(
            children: [
              Expanded(
                child: CustomTextField(
                  controller: step,
                  label: 'Every',
                  keyType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: choice('Interval', unit, {
                  'day': 'Days',
                  'week': 'Weeks',
                  'month': 'Months',
                  'year': 'Years',
                }, (v) => unit = v),
              ),
            ],
          ),
          CustomToggle(
            title: const Text('Record automatically'),
            value: auto,
            onChanged: (v) => setState(() => auto = v),
          ),
          Text(
            auto
                ? 'Records due entries in Insanity, including today. No bank payment is made. Savings always require approval.'
                : 'Review each entry before it is added to your ledger.',
            style: AppType.tileSubtitle,
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          CustomButtonOne(text: 'Save schedule', onTap: busy ? null : save),
        ],
      ),
    );
  }
}

class RecurringPage extends StatefulWidget {
  const RecurringPage({super.key, this.loadEntries});
  final Future<List<List<RowData>>> Function()? loadEntries;
  @override
  State<RecurringPage> createState() => _RecurringPageState();
}

class _RecurringPageState extends State<RecurringPage> {
  late Future<List<List<RowData>>> data;
  bool rules = false;
  @override
  void initState() {
    super.initState();
    data = _fetch();
    scheduleRevision.addListener(load);
  }

  Future<List<List<RowData>>> _fetch() =>
      widget.loadEntries?.call() ??
      Future.wait([recurring.timeline(), recurring.rules()]);

  void load() {
    final next = _fetch();
    setState(() {
      data = next;
    });
  }

  @override
  void dispose() {
    scheduleRevision.removeListener(load);
    super.dispose();
  }

  Future<void> act(RowData r, bool series) async {
    final paused = r['paused'] == 1;
    final action = await chooseOption<String>(
      context,
      title: r['title'] as String,
      selected: null,
      choices: series
          ? {
              'pause': paused ? 'Resume from today' : 'Pause schedule',
              'stop': 'Delete schedule',
            }
          : {
              if (r['state'] != 'upcoming') 'post': 'Record now',
              'edit': 'Change this amount only',
              'skip': 'Skip this occurrence',
            },
    );
    if (!mounted || action == null) return;
    final id = r['id'] as String;
    try {
      switch (action) {
        case 'pause':
          await recurring.pause(id, !paused, DateTime.now());
        case 'stop':
          final yes = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Delete schedule?'),
              content: const Text(
                'Pending and future entries will be removed. Recorded transactions will stay in your ledger.',
              ),
              actions: [
                CustomButtonOne(
                  text: 'Cancel',
                  type: ButtonType.inline,
                  onTap: () => Navigator.pop(c),
                ),
                CustomButtonOne(
                  text: 'Delete',
                  type: ButtonType.danger,
                  onTap: () => Navigator.pop(c, true),
                ),
              ],
            ),
          );
          if (yes != true) return;
          await recurring.remove(id);
        case 'post':
          if (!await saveWithSavings(
            context,
            (release) => recurring.confirm(r, release),
          ))
            return;
        case 'edit':
          final amount = await _amount(
            context,
            'Occurrence amount',
            r['actual'] as int,
          );
          if (amount == null) return;
          await recurring.change(r, amount: amount);
        case 'skip':
          await recurring.change(r, skip: true);
      }
      if (mounted) await _sync(context, changed: action == 'post');
    } catch (e) {
      if (mounted) {
        load();
        _error(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, radius = context.panelRadius;
    final fmt = context.watch<CurrencyCubit>().state.moneyFormat();
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          try {
            await _sync(context);
          } catch (e) {
            if (context.mounted) _error(context, e);
          }
        },
        child: FutureBuilder<List<List<RowData>>>(
          future: data,
          builder: (_, snap) {
            if (snap.hasError)
              return Center(
                child: CustomButtonOne(text: 'Retry', onTap: load),
              );
            if (!snap.hasData)
              return const Center(child: CircularProgressIndicator());
            final rows = snap.requireData[rules ? 1 : 0];
            final pending = snap.requireData.first
                .where((r) => r['state'] != 'upcoming')
                .length;
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 162),
              itemCount: rows.length + 1,
              itemBuilder: (ctx, i) {
                if (i == 0)
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: c.surfaceContainer,
                          borderRadius: BorderRadius.circular(radius),
                        ),
                        child: Row(
                          children: [
                            for (final mode in [false, true])
                              Expanded(
                                child: CustomButtonOne(
                                  type: ButtonType.segment,
                                  text: mode ? 'Schedules' : 'Timeline',
                                  selected: rules == mode,
                                  onTap: () => setState(() => rules = mode),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ValueListenableBuilder<String?>(
                        valueListenable: jobWarning,
                        builder: (_, v, _) => v == null
                            ? const SizedBox.shrink()
                            : Text(v, style: TextStyle(color: c.error)),
                      ),
                      if (rows.isEmpty) ...[
                        const SizedBox(height: 54),
                        Icon(
                          Icons.event_repeat_rounded,
                          size: 52,
                          color: c.tertiary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          snap.requireData.last.isEmpty
                              ? 'Keep bills and income on schedule'
                              : 'No upcoming entries',
                          textAlign: TextAlign.center,
                          style: AppType.heading,
                        ),
                        const SizedBox(height: 14),
                        CustomButtonOne(
                          text: 'New recurring entry',
                          onTap: () => showSchedule(context),
                        ),
                      ] else if (!rules && pending > 0)
                        Text(
                          '$pending awaiting review',
                          style: AppType.tileTitle,
                        ),
                    ],
                  );
                final r = rows[i - 1], income = r['type'] == 'income';
                final scheduled = rules
                    ? 'Every ${r['step']} ${r['unit']}${r['step'] == 1 ? '' : 's'}'
                    : _date.format(DateTime.parse(r['due'] as String));
                final status = rules && r['paused'] == 1
                    ? 'Paused'
                    : r['state'] == 'blocked'
                    ? 'Needs review'
                    : r['state'] == 'pending'
                    ? 'Awaiting confirmation'
                    : r['automatic'] == 1
                    ? 'Automatic'
                    : 'Manual';
                final value = fmt.format(
                  (r[rules ? 'amount' : 'actual'] as int) / 100,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!rules && (i == 1 || r['due'] != rows[i - 2]['due']))
                      SettingsHeading(scheduled),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: c.surfaceContainer,
                        borderRadius: BorderRadius.circular(radius),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          onTap: () => act(r, rules),
                          title: Text(
                            r['title'] as String,
                            style: AppType.tileTitle,
                          ),
                          subtitle: Text(
                            '${rules ? scheduled : r['accountName']}  ·  $status',
                            style: AppType.tileSubtitle,
                          ),
                          trailing: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .32,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                (income ? '+' : '-') + value,
                                style: AppType.tileTitle.copyWith(
                                  color: income ? c.income : c.expense,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

Future<int?> _amount(BuildContext context, String title, int initial) {
  int? value = initial;
  return showDialog<int>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: (initial / 100).toStringAsFixed(2),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: formDecoration(ctx, 'Amount'),
          onChanged: (s) => set(() => value = parseMoney(s)),
        ),
        actions: [
          CustomButtonOne(
            text: 'Cancel',
            type: ButtonType.inline,
            onTap: () => Navigator.pop(c),
          ),
          CustomButtonOne(
            text: 'Save',
            onTap: (value ?? 0) <= 0 ? null : () => Navigator.pop(c, value),
          ),
        ],
      ),
    ),
  );
}

class NotificationSettings extends StatefulWidget {
  const NotificationSettings({super.key});
  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings>
    with WidgetsBindingObserver {
  Map<String, int>? settings;
  bool allowed = false, failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load();
  }

  Future<void> load() async {
    try {
      final options = await recurring.options();
      final ok =
          Platform.isAndroid &&
          await reminders.invokeMethod<bool>('allowed') == true;
      if (mounted)
        setState(() {
          settings = options;
          allowed = ok;
          failed = false;
        });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> save(String key, int value) async {
    try {
      await recurring.setOption(key, value);
      await configureJob();
      if (key == 'enabled' && value == 1 && !allowed)
        await reminders.invokeMethod<void>('permission');
      await load();
      await checkAlerts();
    } catch (e) {
      if (mounted) _error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid)
      return const Center(
        child: Text('System reminders are available on Android.'),
      );
    if (failed)
      return Center(
        child: CustomButtonOne(text: 'Retry', onTap: load),
      );
    final p = settings;
    if (p == null) return const Center(child: CircularProgressIndicator());
    final enabled = p['enabled'] == 1;
    final threshold = p['threshold'] ?? 0;
    final fmt = context.watch<CurrencyCubit>().state.moneyFormat();
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 120),
      children: [
        SettingsPanel(
          children: [
            CustomToggle(
              title: const Text('Allow reminders'),
              value: enabled,
              onChanged: (v) => save('enabled', v ? 1 : 0),
            ),
            if (enabled && !allowed)
              SettingsRow(
                title: 'Allow notifications in Android',
                icon: Icons.notifications_off_outlined,
                onTap: () => save('enabled', 1),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Reminders are local. Android may delay them to save battery. Automatic entries work even when reminders are off.',
          style: AppType.tileSubtitle,
        ),
        if (enabled) ...[
          const SettingsHeading('Notify me about'),
          SettingsPanel(
            children: [
              for (final item in const {
                'payments': 'Upcoming and pending entries',
                'savings': 'Savings contributions',
                'missed': 'Missed contributions',
                'completed': 'Completed goals',
                'low': 'Low available balance',
              }.entries)
                CustomToggle(
                  title: Text(item.value),
                  value: p[item.key] != 0,
                  onChanged: (v) => save(item.key, v ? 1 : 0),
                ),
            ],
          ),
          const SettingsHeading('Preferences'),
          SettingsPanel(
            children: [
              SettingsRow(
                title: 'Remind me',
                value: const {
                  0: 'On the day',
                  1: '1 day before',
                  3: '3 days before',
                  7: '1 week before',
                }[p['lead'] ?? 1],
                onTap: () async {
                  final v = await chooseOption<int>(
                    context,
                    title: 'Reminder time',
                    selected: p['lead'] ?? 1,
                    choices: const {
                      0: 'On the day',
                      1: '1 day before',
                      3: '3 days before',
                      7: '1 week before',
                    },
                  );
                  if (v != null) await save('lead', v);
                },
              ),
              if (p['low'] != 0)
                SettingsRow(
                  title: 'Alert below',
                  value: fmt.format(threshold / 100),
                  onTap: () async {
                    final v = await _amount(
                      context,
                      'Low balance threshold',
                      threshold,
                    );
                    if (v != null) await save('threshold', v);
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}
