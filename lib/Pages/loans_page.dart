import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../Bloc/Settings/customization.dart';
import '../Bloc/Settings/payment_preferences.dart';
import '../Bloc/currency/currency_cubit.dart';
import '../Bloc/recurring.dart';
import '../Bloc/transactions/transaction_bloc.dart';
import '../Bloc/transactions/transaction_event.dart';
import '../Database/database_helper.dart';
import '../Database/loan_store.dart';
import '../Database/recurring_store.dart';
import '../Database/savings_store.dart' show requireMoney;
import '../Model/loan.dart';
import '../Model/savings.dart';
import '../Model/transaction_model.dart';
import '../Theme/app_type.dart';
import '../Theme/theme.dart';
import '../Widgets/Custom/choice_sheet.dart';
import '../Widgets/Custom/custom_button_one.dart';
import '../Theme/motion.dart';

import '../Widgets/Custom/settings_panel.dart';
import '../Widgets/Transaction/release_sheet.dart';
import '../Widgets/Transaction/transaction_controls.dart';
import '../Widgets/default_payment_method.dart';

part 'loan_forms.dart';
part 'loan_cards.dart';

LoanStore get _store => LoanStore(ledgerDatabase);
String _date(DateTime date) => DateFormat.yMMMd().format(date);
String _money(BuildContext c, int amount) =>
    c.read<CurrencyCubit>().state.moneyFormat().format(amount / 100);
void _changed(BuildContext c) {
  c.read<TransactionBloc>().add(const LoadTransactions());
  configureJob();
}

Future<T?> _sheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      sheetAnimationStyle: Motion.sheet(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.settings.number(Option.corners)),
        ),
      ),
      builder: (_) => child,
    );

class LoansPage extends StatefulWidget {
  const LoansPage({super.key, this.load, this.agreement});
  final String? agreement;
  final Future<List<Loan>> Function()? load;
  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  String tab = 'Overview';
  String? person;
  bool archive = false, opened = false, bank = false;
  Object? source;
  late Future<List<Loan>> data;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<TransactionBloc>().state;
    context.watch<CurrencyCubit>();
    if (source != s) {
      source = s;
      data = widget.load?.call() ?? _store.all();
    }
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      body: FutureBuilder<List<Loan>>(
        future: data,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return Center(
              child: TextButton(
                onPressed: () => setState(() => source = null),
                child: const Text('Retry loans'),
              ),
            );
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final all = snapshot.requireData;
          if (!opened && widget.agreement != null) {
            opened = true;
            final selected = all
                .where((l) => l.id == widget.agreement)
                .firstOrNull;
            if (selected != null) {
              archive = selected.archived;
              person = selected.person;
              bank = selected.bank;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && ModalRoute.of(context)?.isCurrent == true)
                  _sheet(context, _Agreement(selected));
              });
            }
          }
          final rows = all
              .where(
                (l) =>
                    l.archived == archive &&
                    (person == null || l.person == person) &&
                    (tab == 'Overview' || l.lent == (tab == 'Lent')),
              )
              .toList();
          int sum(Iterable<Loan> list, bool lent) => list
              .where((l) => l.lent == lent)
              .fold(0, (s, l) => s + l.remaining);
          final grouped = <String, List<Loan>>{};
          for (final l in rows) {
            (grouped[l.person] ??= []).add(l);
          }
          final due = rows.where((l) => l.nextDue != null).toList()
            ..sort((a, b) => a.nextDue!.compareTo(b.nextDue!));
          final receive = sum(rows, true), owe = sum(rows, false);
          Widget metric(String title, int amount, Color ink) => Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppType.tileSubtitle),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _money(context, amount),
                    style: AppType.heading.copyWith(fontSize: 21, color: ink),
                  ),
                ),
              ],
            ),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 125),
            children: [
              Container(
                decoration: BoxDecoration(
                  color: c.surfaceContainer,
                  borderRadius: BorderRadius.circular(context.panelRadius),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    for (final mode in ['Overview', 'Lent', 'Borrowed'])
                      Expanded(
                        child: CustomButtonOne(
                          type: ButtonType.segment,
                          text: mode,
                          selected: mode == tab,
                          onTap: () => setState(() => tab = mode),
                        ),
                      ),
                  ],
                ),
              ),
              if (person != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    label: Text(
                      all.where((l) => l.person == person).firstOrNull?.name ??
                          'All people',
                    ),
                    onDeleted: () => setState(() {
                      person = null;
                      bank = false;
                    }),
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(18),
                margin: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(context.panelRadius),
                  gradient: LinearGradient(
                    colors: [
                      Color.alphaBlend(
                        c.tertiary.withValues(alpha: .14),
                        c.surfaceContainer,
                      ),
                      c.surfaceContainer,
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        metric('To receive', receive, c.income),
                        const SizedBox(width: 10),
                        metric('To repay', owe, c.expense),
                      ],
                    ),
                    const Divider(height: 26),
                    Text(
                      'Net outstanding  ${_money(context, receive - owe)}',
                      style: AppType.tileTitle,
                    ),
                    Text(
                      '${rows.where((l) => l.overdue).length} overdue · ${rows.where((l) => l.remaining > 0).length} open',
                      style: AppType.tileSubtitle,
                    ),
                    if (rows.any((l) => l.interestPaid != 0)) ...[
                      const SizedBox(height: 12),
                      for (final lent in [true, false])
                        _Fact(
                          lent ? 'Interest received' : 'Interest paid',
                          _money(
                            context,
                            rows
                                .where((l) => l.lent == lent)
                                .fold<int>(0, (a, l) => a + l.interestPaid),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: CustomButtonOne(
                      icon: Icons.add_rounded,
                      text: 'New loan',
                      onTap: () async {
                        if (await _sheet<bool>(
                                  context,
                                  _LoanForm(
                                    person: person,
                                    bank: bank,
                                    lent: !bank && tab != 'Borrowed',
                                  ),
                                ) ==
                                true &&
                            mounted)
                          setState(() {
                            archive = false;
                            tab = 'Overview';
                            person = null;
                            bank = false;
                            source = null;
                          });
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'People & banks',
                    icon: const Icon(Icons.people_outline),
                    onPressed: () async {
                      final id = await _sheet<String>(context, const _People());
                      final selectedBank =
                          id != null &&
                          (await _store.people()).any(
                            (p) => p['id'] == id && p['bank'] == 1,
                          );
                      if (mounted)
                        setState(() {
                          source = null;
                          if (id != null) {
                            person = id;
                            bank = selectedBank;
                            tab = 'Overview';
                          }
                        });
                    },
                  ),
                  IconButton(
                    tooltip: archive ? 'Show current' : 'Show archived',
                    icon: Icon(
                      archive
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined,
                    ),
                    onPressed: () => setState(() => archive = !archive),
                  ),
                ],
              ),
              if (archive) const SettingsHeading('Archived agreements'),
              if (due.isNotEmpty) ...[
                const SettingsHeading('Upcoming & overdue'),
                SettingsPanel(
                  children: [
                    for (final l in due.take(4))
                      ListTile(
                        title: Text(l.name),
                        subtitle: Text(
                          '${l.lent ? "Receive" : "Pay"} · ${_date(l.nextDue!)}',
                        ),
                        trailing: Icon(
                          Icons.event_outlined,
                          color: l.nextDue!.isBefore(dayOnly(DateTime.now()))
                              ? c.error
                              : c.tertiary,
                        ),
                        onTap: () => _sheet(context, _Agreement(l)),
                      ),
                  ],
                ),
              ],
              const SettingsHeading('People & banks'),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'No agreements here yet. Add a loan or link a payment from the transaction editor.',
                  ),
                ),
              for (final list in grouped.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SettingsPanel(
                    children: [
                      ExpansionTile(
                        key: ValueKey((
                          list.first.person,
                          tab,
                          archive,
                          person,
                        )),
                        initiallyExpanded:
                            person != null || grouped.length == 1,
                        shape: const Border(),
                        collapsedShape: const Border(),
                        leading: _avatar(list.first.row),
                        title: Text(list.first.name),
                        subtitle: Text(
                          'Receive ${_money(context, sum(list, true))} · Repay ${_money(context, sum(list, false))}',
                        ),
                        children: [
                          for (final l in list) ...[
                            Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: c.onSurface.withValues(alpha: .08),
                            ),
                            _AgreementCard(l),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              if (rows.isNotEmpty) ...[
                const SettingsHeading('Recent activity'),
                ...([
                      for (final l in rows)
                        for (final r in [l.row, ...l.movements]) (l, r),
                    ]..sort(
                      (a, b) => (b.$2['transaction_timestamp'] as int)
                          .compareTo(a.$2['transaction_timestamp'] as int),
                    ))
                    .take(8)
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _MovementCard(
                          e.$1,
                          e.$2,
                          showPerson: true,
                          onTap: () => _sheet(context, _Agreement(e.$1)),
                        ),
                      ),
                    ),
              ],
            ],
          );
        },
      ),
    );
  }
}

Widget _avatar(RowData person) {
  final photo = person['photo'] as String?;
  final valid = photo != null && File(photo).existsSync();
  return CircleAvatar(
    foregroundImage: valid ? FileImage(File(photo)) : null,
    child: person['bank'] == 1
        ? const Icon(Icons.account_balance_outlined)
        : Text((person['name'] as String).characters.first.toUpperCase()),
  );
}

class _Agreement extends StatelessWidget {
  const _Agreement(this.loan);
  final Loan loan;
  @override
  Widget build(BuildContext context) {
    final l = loan;
    String money(int n) => _money(context, n);
    Future<void> change(Future<void> Function() action) async {
      try {
        await action();
        if (context.mounted) {
          _changed(context);
          Navigator.pop(context);
        }
      } catch (e) {
        if (context.mounted) await _message(context, e.toString());
      }
    }

    Future<void> modify(RowData? entry, {bool advance = false}) async {
      final done = await _sheet<bool>(
        context,
        _LoanForm(
          loan: l,
          advance: advance,
          source: entry,
          editing: entry != null,
          lent: l.lent,
        ),
      );
      if (done == true && context.mounted) Navigator.pop(context);
    }

    Future<void> remove(RowData r) async {
      if (await _confirm(
        context,
        'Delete this entry?',
        'This also removes its ledger transaction and recalculates the outstanding amount.',
      )) {
        await change(() => deleteTransaction(r['id'] as String));
      }
    }

    return _Content(
      children: [
        Row(
          children: [
            _avatar(l.row),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.name, style: AppType.pageTitle),
                  Text(l.row['title'] as String, style: AppType.tileSubtitle),
                ],
              ),
            ),
          ],
        ),
        _LoanSummary(l),
        if (l.remaining > 0) ...[
          CustomButtonOne(
            text: 'Record repayment',
            icon: Icons.check_circle_outline,
            onTap: () => modify(null),
          ),
          CustomButtonOne(
            text: l.lent ? 'Lend more' : 'Borrow more',
            icon: Icons.add_rounded,
            type: ButtonType.secondary,
            onTap: () => modify(null, advance: true),
          ),
        ],
        const SettingsHeading('Transaction history'),
        for (final r in [...l.movements.reversed, l.row])
          _MovementCard(
            l,
            r,
            onTap: l.archived || l.writtenOff ? null : () => modify(r),
            remove: l.archived || l.writtenOff ? null : () => remove(r),
          ),
        if (!l.archived && !l.writtenOff)
          CustomButtonOne(
            text: 'Edit agreement',
            type: ButtonType.secondary,
            icon: Icons.edit_outlined,
            onTap: () => modify(l.row),
          ),
        if (!l.archived)
          TextButton(
            onPressed: () async {
              if (await _sheet<String>(
                        context,
                        _PersonForm(person: {...l.row, 'id': l.person}),
                      ) !=
                      null &&
                  context.mounted) {
                _changed(context);
                Navigator.pop(context);
              }
            },
            child: Text(l.bank ? 'Edit bank' : 'Edit person'),
          ),
        if (l.remaining == 0)
          TextButton(
            onPressed: () =>
                change(() => _store.status(l.id, archive: !l.archived)),
            child: Text(l.archived ? 'Restore' : 'Archive'),
          ),
        if (!l.archived && (l.writtenOff || l.remaining > 0))
          TextButton(
            onPressed: () async {
              if (await _confirm(
                context,
                l.writtenOff
                    ? 'Reopen agreement?'
                    : 'Write off ${money(l.remaining)}?',
                l.writtenOff
                    ? 'Accrued interest will be recalculated.'
                    : 'This closes the debt and adjusts net worth without moving cash.',
              )) {
                await change(
                  () => _store.status(l.id, writeOff: !l.writtenOff),
                );
              }
            },
            child: Text(
              l.writtenOff ? 'Reopen agreement' : 'Write off balance',
            ),
          ),
      ],
    );
  }
}
