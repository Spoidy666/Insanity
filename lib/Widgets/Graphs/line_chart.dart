import 'graph_sheet.dart';
import '../Custom/custom_button_one.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Bloc/currency/currency_cubit.dart';
import '../../Database/ledger_queries.dart';
import '../../Model/transaction_model.dart';
import '../../Theme/app_type.dart';
import '../../Theme/motion.dart';
import 'chart_data.dart';
import 'chart_panel.dart';

class ExpenseLineChartCard extends StatelessWidget {
  const ExpenseLineChartCard({
    super.key,
    required this.type,
    required this.filter,
    this.advanced = const LedgerFilter(),
    this.full = false,
    this.embedded = false,
  });
  final Type type;
  final DateFilter? filter;
  final LedgerFilter advanced;
  final bool full;
  final bool embedded;
  String tick(int bucket) {
    final date = filter?.date;
    if (date == null)
      return DateFormat(
        'MMM yy',
      ).format(DateTime(bucket ~/ 12, bucket % 12 + 1));
    if (filter!.mode == DateFilterMode.day)
      return '${bucket.toString().padLeft(2, '0')}:00';
    return DateFormat('d MMM').format(DateTime(date.year, date.month, bucket));
  }

  Future<void> _periods(
    BuildContext context,
    Map<int, double> data,
    NumberFormat money,
    String title,
  ) async {
    final keys = data.keys.where((k) => data[k]! > 0).toList()
      ..sort((a, b) => b.compareTo(a));
    final total = data.values.fold<double>(0, (sum, v) => sum + v);
    final selected = await graphSheet<int>(
      context,
      title: title,
      detail: '${keys.length} periods · ${money.format(total)}',
      icon: Icons.show_chart_rounded,
      child: ListView.builder(
        itemCount: keys.length,
        itemBuilder: (context, i) {
          final k = keys[i], value = data[k]!;
          return GraphRow(
            child: ListTile(
              title: Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [Text(tick(k)), Text(money.format(value))],
              ),
              subtitle: LinearProgressIndicator(
                value: value / total,
                color: Theme.of(context).colorScheme.tertiary,
                borderRadius: BorderRadius.circular(6),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(context, k),
            ),
          );
        },
      ),
    );
    if (selected == null || !context.mounted) return;
    final date = filter?.date;
    final period = date == null
        ? DateFilter(
            DateTime(selected ~/ 12, selected % 12 + 1),
            DateFilterMode.month,
          )
        : filter!.mode == DateFilterMode.month
        ? DateFilter(
            DateTime(date.year, date.month, selected),
            DateFilterMode.day,
          )
        : filter;
    await showChartTransactions(
      context,
      type,
      period,
      tick(selected),
      advanced: advanced,
      hour: filter?.mode == DateFilterMode.day ? selected : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = scopeFor(type.name, filter, advanced: advanced);
    final title = switch (filter?.mode) {
      DateFilterMode.day => 'Hourly trend',
      DateFilterMode.month => 'Daily trend',
      null => 'Monthly trend',
    };
    final color = Theme.of(context).colorScheme;
    final settings = context.watchSection(Section.charts);
    final money = context.watch<CurrencyCubit>().state.moneyFormat();
    final compact = NumberFormat.compact();
    final corners = context.panelRadius;
    final plotHeight = full
        ? (MediaQuery.sizeOf(context).height - 210).clamp(210.0, 650.0)
        : 205.0;
    return ChartData<Map<int, double>>(
      loadingHeight:
          plotHeight + 28 + 16 + 40 + (full ? 24 : kMinInteractiveDimension),
      key: ValueKey(type),
      load: (bloc) => bloc.series(scope),
      builder: (context, data, _) {
        if (data.isEmpty || data.values.every((x) => x == 0))
          return const SizedBox.shrink();
        final peak = data.values.reduce((a, b) => a > b ? a : b);
        final keys = data.keys.toList()..sort();
        final single = keys.length == 1;
        final first = keys.first.toDouble(), last = keys.last.toDouble();
        final stride = ((keys.length - 1) / 3).ceil().clamp(1, keys.length);
        final tone = color.tertiary;
        return Container(
          margin: embedded
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 12),
          padding: embedded ? EdgeInsets.zero : const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: embedded
                ? color.surfaceContainerLow
                : color.surfaceContainer,
            borderRadius: BorderRadius.circular(corners),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: AppType.heading,
                      maxLines: embedded ? 1 : null,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!full)
                    IconButton(
                      tooltip: 'Expand trend',
                      icon: const Icon(Icons.fullscreen_rounded),
                      onPressed: () => expandChart(
                        context,
                        type == Type.income ? 'Income' : 'Expenses',
                        ExpenseLineChartCard(
                          type: type,
                          filter: filter,
                          advanced: advanced,
                          full: true,
                        ),
                      ),
                    ),
                ],
              ),
              if (!embedded) const SizedBox(height: 16),
              Flexible(
                fit: FlexFit.loose,
                child: SizedBox(
                  height: plotHeight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 22),
                    child: LineChart(
                      LineChartData(
                        baselineX: first,
                        minX: single ? first - 1 : first,
                        maxX: single ? last + 1 : last,
                        minY: 0,
                        maxY: peak * 1.12,
                        borderData: FlBorderData(show: false),
                        gridData: FlGridData(
                          drawVerticalLine: false,
                          horizontalInterval: peak / 3,
                          getDrawingHorizontalLine: (_) => FlLine(
                            color: color.onSurface.withValues(alpha: .09),
                            strokeWidth: 1,
                          ),
                        ),
                        titlesData: FlTitlesData(
                          rightTitles: const AxisTitles(),
                          topTitles: const AxisTitles(),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: peak / 3,
                              reservedSize: 44,
                              maxIncluded: false,
                              getTitlesWidget: (v, meta) => Text(
                                compact.format(v),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: stride.toDouble(),
                              reservedSize: 30,
                              getTitlesWidget: (v, meta) {
                                if (single
                                    ? v != first
                                    : (v - first) % stride != 0)
                                  return const SizedBox.shrink();
                                return SideTitleWidget(
                                  meta: meta,
                                  child: Text(
                                    tick(v.toInt()),
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            getTooltipColor: (_) => color.inverseSurface,
                            getTooltipItems: (spots) => [
                              for (final p in spots)
                                LineTooltipItem(
                                  '${tick(p.x.toInt())}\n${money.format(p.y)}',
                                  AppType.tileTitle.copyWith(
                                    color: color.onInverseSurface,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (final k in keys)
                                FlSpot(k.toDouble(), data[k]!),
                            ],
                            isCurved: true,
                            curveSmoothness: .2,
                            preventCurveOverShooting: true,
                            barWidth: 3,
                            isStrokeCapRound: true,
                            color: tone,
                            dotData: FlDotData(show: single),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  tone.withValues(alpha: .22),
                                  tone.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      key: ValueKey(filter?.mode),
                      duration: settings.enabled(Option.animateCharts)
                          ? Motion.chart(context)
                          : Duration.zero,
                    ),
                  ),
                ),
              ),
              CustomButtonOne(
                text: 'View breakdown',
                type: ButtonType.inline,
                icon: Icons.sort_rounded,
                foreground: color.onSurface,
                onTap: () => _periods(context, data, money, title),
              ),
            ],
          ),
        );
      },
    );
  }
}
