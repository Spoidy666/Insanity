import '../Widgets/Cards/home_balance_container.dart';
import 'package:fl_chart/fl_chart.dart';
import '../Theme/motion.dart';
import '../Widgets/Graphs/chart_model.dart';
import '../Widgets/Graphs/bar_graph.dart';
import '../Widgets/Graphs/pie_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../Bloc/Settings/customization.dart';
import '../Bloc/currency/currency_cubit.dart';
import '../Theme/app_type.dart';
import '../Theme/theme.dart';
import '../Widgets/Cards/transaction_tile.dart';

/// Demonstrations use sample rows only. No actions reach the transaction bloc.
class CustomizationPreview extends StatefulWidget {
  const CustomizationPreview({
    super.key,
    required this.section,
    required this.options,
  });
  final Section section;
  final Customization options;
  @override
  State<CustomizationPreview> createState() => _PreviewState();
}

class _PreviewState extends State<CustomizationPreview> {
  bool expanded = false;
  String? action;
  double distance = 0;
  @override
  void didUpdateWidget(CustomizationPreview old) {
    super.didUpdateWidget(old);
    if (old.options != widget.options) {
      action = null;
      if (old.options[Option.collapse] != widget.options[Option.collapse])
        expanded = false;
    }
  }

  void simulate(Option option) {
    if (widget.options.enabled(Option.haptics) &&
        widget.options[option] != 'None')
      HapticFeedback.selectionClick();
    setState(() => action = '${option.label} · ${widget.options[option]}');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.section == Section.appearance) return const SizedBox.shrink();
    final p = widget.options;
    final c = Theme.of(context).colorScheme;
    final formatter = context.watch<CurrencyCubit>().state.moneyFormat();
    final tiles = context.watchSection(Section.tiles);
    final now = DateTime.now();
    final hidden = p.enabled(Option.private);
    String money(num n) => hidden ? '••••' : formatter.format(n);
    Widget sample({bool income = false, bool first = true, bool last = true}) =>
        IgnorePointer(
          child: TransactionTile(
            iconKey: income ? 'salary' : 'food',
            first: first,
            last: last,
            formatter: formatter,
            options: tiles,
            categoryName: income ? 'Salary' : 'Food',
            transaction: {
              'title': income ? 'Payday' : 'Coffee',
              'amount': income ? 15000.0 : 125.0,
              'type': income ? 'income' : 'expense',
              'method': income ? 'card' : 'upi',
              'transaction_timestamp': now.millisecondsSinceEpoch,
            },
            onTap: () {},
          ),
        );
    Widget pair(String label, String value, {Color? color}) => Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.tileSubtitle,
          ),
        ),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: AppType.tileTitle.copyWith(color: color ?? c.onSurface),
              ),
            ),
          ),
        ),
      ],
    );
    final grouped = p[Option.grouping] != 'None';
    final daily = p[Option.grouping] == 'Day';
    final collapse = grouped && p.enabled(Option.collapse);
    Widget chart() {
      final model = ChartModel(
        {'a': 420.0, 'b': 225.0, 'c': 175.0},
        {'a': 'Food', 'b': 'Travel', 'c': 'Bills'},
        p,
        Theme.of(context).brightness,
      );
      return SizedBox(
        height: 166,
        child: p[Option.defaultChart] == 'Line'
            ? LineChart(
                LineChartData(
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      color: c.tertiary,
                      barWidth: 3,
                      isCurved: true,
                      spots: const [
                        FlSpot(0, 1),
                        FlSpot(1, 3),
                        FlSpot(2, 2),
                        FlSpot(3, 4),
                        FlSpot(4, 3),
                      ],
                    ),
                  ],
                ),
              )
            : p[Option.defaultChart] == 'Bars'
            ? CategoryBars(data: model, format: formatter, label: 'Expenses')
            : CategoryDonut(data: model, format: formatter, label: 'Expenses'),
      );
    }

    final show = switch (widget.section) {
      Section.charts => chart(),
      Section.tiles => Column(
        children: [sample(last: false), sample(income: true, first: false)],
      ),
      Section.home => HomeBalanceContainer(
        key: ValueKey(hidden),
        preview: true,
      ),
      Section.groups => Column(
        children: [
          if (grouped)
            InkWell(
              onTap: collapse
                  ? () => setState(() => expanded = !expanded)
                  : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  children: [
                    if (!daily || p.enabled(Option.monthlyNet))
                      pair(
                        DateFormat.yMMMM().format(now),
                        p.enabled(Option.monthlyNet) ? '−${money(125)}' : '',
                        color: c.expense,
                      ),
                    if (daily)
                      pair(
                        p.enabled(Option.relative)
                            ? 'Today'
                            : DateFormat.yMMMd().format(now),
                        p.enabled(Option.dailyNet) ? '−${money(125)}' : '',
                        color: c.expense,
                      ),
                    if (collapse)
                      AnimatedRotation(
                        turns: expanded ? 0 : .25,
                        duration: Motion.select(context),
                        curve: Motion.ease,
                        child: const Icon(Icons.chevron_right, size: 18),
                      ),
                  ],
                ),
              ),
            ),
          AnimatedSize(
            duration: Motion.select(context),
            curve: Motion.ease,
            alignment: Alignment.topCenter,
            child: collapse && expanded ? const SizedBox.shrink() : sample(),
          ),
        ],
      ),
      Section.gestures => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => distance = 0,
        onHorizontalDragUpdate: (d) => distance += d.delta.dx,
        onHorizontalDragEnd: (d) {
          if (distance.abs() > 20)
            simulate(distance < 0 ? Option.left : Option.right);
        },
        onLongPress: () => simulate(Option.hold),
        child: Column(
          children: [
            sample(),
            Text(
              action ?? 'Swipe or hold to try an action',
              style: AppType.tileSubtitle,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
      Section.appearance => const SizedBox.shrink(),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text('Live preview', style: AppType.tileSubtitle),
        ),
        show,
      ],
    );
  }
}
