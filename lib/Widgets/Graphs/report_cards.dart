import 'graph_sheet.dart';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Bloc/currency/currency_cubit.dart';
import '../../Database/graph_report.dart';
import '../../Database/ledger_queries.dart';
import '../../Model/transaction_model.dart';
import '../../Theme/app_type.dart';
import '../../Theme/theme.dart';
import '../../Theme/motion.dart';
import '../Custom/choice_sheet.dart';
import 'chart_data.dart';
import 'chart_panel.dart';
import 'graph_layout.dart';

part 'spending_calendar.dart';
part 'period_plot.dart';

class GraphSummary extends StatelessWidget {
  const GraphSummary({super.key, required this.tab, required this.data});
  final GraphTab tab;
  final GraphReport data;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final format = context.watch<CurrencyCubit>().state.moneyFormat();
    final income = GraphReport.sum(data.income),
        expense = GraphReport.sum(data.expenses);
    final (label, total, sub, tint) = switch (tab) {
      GraphTab.overview => (
        'Net cash flow',
        data.net,
        'Income minus expenses, excluding loan principal',
        data.net < 0 ? c.expense : c.income,
      ),
      GraphTab.income => (
        'Total income',
        income,
        data.incomeAccounts.length == 1
            ? '1 receiving account'
            : '${data.incomeAccounts.length} receiving accounts',
        c.income,
      ),
      GraphTab.expenses => (
        'Total expenses',
        expense,
        data.categories.length == 1
            ? '1 spending category'
            : '${data.categories.length} spending categories',
        c.expense,
      ),
      GraphTab.savings => (
        data.filter == null ? 'Total saved' : 'Saved at period end',
        data.saved,
        'Net change  ${format.format(GraphReport.sum(data.savings))}',
        c.tertiary,
      ),
    };
    Widget figure(String text, double n, Color ink) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: AppType.tileSubtitle.copyWith(color: c.onSurfaceVariant),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              format.format(n),
              style: AppType.heading.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.panelRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(tint.withValues(alpha: .13), c.surfaceContainer),
            c.surfaceContainer,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                switch (tab) {
                  GraphTab.overview => Icons.swap_vert_rounded,
                  GraphTab.income => Icons.south_west_rounded,
                  GraphTab.expenses => Icons.north_east_rounded,
                  GraphTab.savings => Icons.savings_outlined,
                },
                color: tint,
                size: 18,
              ),
              const SizedBox(width: 7),
              Expanded(child: Text(label, style: AppType.tileTitle)),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              format.format(total),
              style: AppType.heading.copyWith(
                fontSize: 32,
                letterSpacing: -.7,
                color: c.onSurface,
              ),
            ),
          ),
          if (tab == GraphTab.overview) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                figure('Income', income, c.income),
                const SizedBox(width: 14),
                figure('Expenses', expense, c.expense),
              ],
            ),
          ] else
            Text(
              sub,
              style: AppType.tileSubtitle.copyWith(color: c.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.data,
    required this.tab,
    required this.kind,
    required this.names,
  });
  final GraphReport data;
  final GraphTab tab;
  final GraphKind kind;
  final Map<String, String> names;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final format = context.watch<CurrencyCubit>().state.moneyFormat();
    final money = format.format;
    final body = switch (kind) {
      GraphKind.people => _Shares(values: data.people),
      GraphKind.interest => _Shares(values: data.interest),
      GraphKind.debt || GraphKind.worth => _PeriodPlot(data: data, kind: kind),
      GraphKind.calendar => _SpendingCalendar(data: data),
      GraphKind.goals => _Goals(data: data),
      GraphKind.methods => _Shares(
        values: {
          for (final e in data.methods.entries)
            switch (e.key) {
              'CASH' => 'Cash',
              'CARD' => 'Card',
              _ => e.key,
            }: e.value,
        },
      ),
      GraphKind.accounts => _Shares(
        values: tab == GraphTab.income
            ? data.incomeAccounts
            : data.expenseAccounts,
      ),
      GraphKind.recurring => _Shares(values: data.recurrence),
      GraphKind.categories => _CategoryPlot(data: data, names: names),
      GraphKind.growth ||
      GraphKind.balance ||
      GraphKind.flow ||
      GraphKind.comparison => _PeriodPlot(data: data, kind: kind),
      _ => throw StateError('Use ChartPanel for category charts'),
    };
    final caption = switch (kind) {
      GraphKind.debt => 'Lent minus borrowed, excluding unpaid interest',
      GraphKind.worth => 'Account balances plus net outstanding principal',
      GraphKind.people => 'Outstanding at period end',
      GraphKind.interest => 'Interest received and paid during this period',
      GraphKind.balance => 'Opening balance  ${money(data.opening)}',
      GraphKind.growth => 'Starting savings  ${money(data.savedBefore)}',
      GraphKind.goals => 'Savings at period end against current targets',
      GraphKind.recurring =>
        'Older payments use the original “Recurring” note.',
      _ => null,
    };
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(context.panelRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(kind.title, style: AppType.heading),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                caption,
                style: AppType.tileSubtitle.copyWith(color: c.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 14),
          body,
        ],
      ),
    );
  }
}

class _Shares extends StatelessWidget {
  const _Shares({required this.values});
  final Map<String, double> values;
  @override
  Widget build(BuildContext context) {
    final sorted = values.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = values.values.fold<double>(0, (sum, v) => sum + v);
    if (total <= 0) return const Text('No payments for this period');
    final money = context.watch<CurrencyCubit>().state.moneyFormat();
    return Column(
      children: [
        for (final item in sorted)
          _Meter(
            label: item.key,
            amount: money.format(item.value),
            value: item.value / total,
          ),
      ],
    );
  }
}

class _Goals extends StatelessWidget {
  const _Goals({required this.data});
  final GraphReport data;
  @override
  Widget build(BuildContext context) {
    if (data.goals.isEmpty)
      return const Text('No savings goals for this period.');
    final money = context.watch<CurrencyCubit>().state.moneyFormat();
    return Column(
      children: [
        for (final goal in data.goals)
          _Meter(
            label: goal.name,
            amount: goal.target == null
                ? '${money.format(goal.held)} · No target'
                : '${money.format(goal.held)} / ${money.format(goal.target)}',
            value: goal.target == null ? null : goal.held / goal.target!,
          ),
      ],
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({
    required this.label,
    required this.amount,
    required this.value,
  });
  final String label, amount;
  final double? value;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            children: [
              Text(label, style: AppType.tileTitle),
              Text(amount, style: AppType.tileTitle),
            ],
          ),
          if (value != null)
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: value!.clamp(0, 1),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(6),
                    color: c.tertiary,
                    backgroundColor: c.onSurface.withValues(alpha: .08),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  NumberFormat.percentPattern().format(value),
                  style: AppType.tileSubtitle,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
