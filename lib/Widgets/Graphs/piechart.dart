import '../../Theme/theme.dart';
import 'chart_data.dart';
import '../../Database/ledger_queries.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Model/transaction_model.dart';

class ExpensePieChartCard extends StatelessWidget {
  final Type type;
  final DateFilter? dateFilter;

  const ExpensePieChartCard({
    super.key,
    required this.type,
    required this.dateFilter,
  });

  Color _generateColor(int index, int total) {
    final hue = (360.0 / total) * index;
    return HSVColor.fromAHSV(1.0, hue, 0.65, 0.85).toColor();
  }

  @override
  Widget build(BuildContext context) {
    return categoryChart(scopeFor(type.name, dateFilter), (data) {
      if (data.isEmpty) {
        return const SizedBox.shrink();
      }

      final keys = data.keys.toList();
      final totalAmount = data.values.reduce((a, b) => a + b);

      if (totalAmount <= 0) return const SizedBox.shrink();
      final Map<String, Color> colorMap = {};
      for (int i = 0; i < keys.length; i++) {
        colorMap[keys[i]] = _generateColor(i, keys.length);
      }

      return Container(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Chart",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 26),
            SizedBox(
              height: 160,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 5,
                  centerSpaceRadius: 60,
                  sections: data.entries.map((entry) {
                    final color = colorMap[entry.key]!;
                    return PieChartSectionData(
                      value: entry.value,
                      color: color,
                      radius: 35,
                      title:
                          "${((entry.value / totalAmount) * 100).toStringAsFixed(1)}%",
                      titleStyle: TextStyle(
                        color: monochromeOn(color),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 16),
            BlocBuilder<CurrencyCubit, AppCurrency>(
              builder: (context, currency) {
                return Column(
                  children: data.entries.map((e) {
                    final color = colorMap[e.key]!;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(e.key)),
                          Text(
                            currency.moneyFormat().format(e.value),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      );
    });
  }
}
