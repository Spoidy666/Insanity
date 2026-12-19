import 'chart_data.dart';
import '../../Database/ledger_queries.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:spring_autumn/Model/transaction_model.dart';

class ExpenseBarChartCard extends StatelessWidget {
  final Type type;
  final DateFilter? dateFilter;

  const ExpenseBarChartCard({
    super.key,
    required this.type,
    required this.dateFilter,
  });

  Color _generateColor(int index, int total) {
    final hue = (360.0 / total) * index;
    return HSVColor.fromAHSV(1, hue, 0.65, 0.85).toColor();
  }

  @override
  Widget build(BuildContext context) {
    return categoryChart(scopeFor(type.name, dateFilter), (data) {
      if (data.isEmpty) {
        return const SizedBox.shrink();
      }

      final keys = data.keys.toList();

      return Container(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "By Category",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 260,
              child: BarChart(
                BarChartData(
                  borderData: FlBorderData(show: true),
                  alignment: BarChartAlignment.spaceAround,
                  gridData: FlGridData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= keys.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              keys[index],
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(keys.length, (i) {
                    final value = data[keys[i]]!;
                    final color = _generateColor(i, keys.length);
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: value,
                          color: color,
                          width: 18,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}
