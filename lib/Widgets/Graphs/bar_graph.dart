import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../Theme/app_type.dart';
import 'chart_model.dart';

class CategoryBars extends StatefulWidget {
  const CategoryBars({
    super.key,
    required this.data,
    required this.format,
    required this.label,
  });
  final ChartModel data;
  final NumberFormat format;
  final String label;
  @override
  State<CategoryBars> createState() => _BarsState();
}

class _BarsState extends State<CategoryBars> {
  String? selected;
  @override
  Widget build(BuildContext context) {
    final model = widget.data;
    final items = model.slices;
    final active = items.where((e) => e.id == selected).firstOrNull;
    final ink = Theme.of(context).colorScheme.onSurface;
    return Column(
      children: [
        SizedBox(
          height: 36,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              active == null
                  ? '${widget.label}  ${widget.format.format(model.total)}'
                  : '${active.name}   ${widget.format.format(active.value)}   ${model.share(active)}',
              style: AppType.heading,
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final step = box.maxWidth / items.length;
              return BarChart(
                BarChartData(
                  maxY: items.first.value * 1.08,
                  minY: 0,
                  alignment: BarChartAlignment.spaceAround,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: items.first.value / 4,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: ink.withValues(alpha: .09),
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: step >= 36,
                        reservedSize: 30,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= items.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: SizedBox(
                              width: step - 4,
                              child: Text(
                                items[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: AppType.tileSubtitle,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    handleBuiltInTouches: false,
                    touchCallback: (event, res) {
                      if (event is! FlTapUpEvent) return;
                      final i = res?.spot?.touchedBarGroupIndex;
                      final id = i == null || i >= items.length
                          ? null
                          : items[i].id;
                      setState(() => selected = id == selected ? null : id);
                    },
                  ),
                  barGroups: [
                    for (final (i, s) in items.indexed)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: s.value,
                            width: math.min(35, step * .62),
                            color: active == null || active == s
                                ? s.color
                                : s.color.withValues(alpha: .32),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                duration: model.duration(context),
              );
            },
          ),
        ),
      ],
    );
  }
}
