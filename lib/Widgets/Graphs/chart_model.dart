import 'package:flutter/material.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Theme/motion.dart';

typedef Slice = ({String id, String name, double value, Color color});

class ChartModel {
  final List<Slice> slices;
  final double total;
  final Customization settings;
  ChartModel(
    Map<String, double> totals,
    Map<String, String> names,
    this.settings,
    Brightness brightness,
  ) : total = totals.values
          .where((v) => v > 0)
          .fold<double>(0, (a, b) => a + b),
      slices =
          [
            for (final e in totals.entries)
              if (e.value > 0)
                (
                  id: e.key,
                  name: names[e.key] ?? 'Unknown',
                  value: e.value,
                  color: _color(e.key, settings, brightness),
                ),
          ]..sort(
            (a, b) => b.value.compareTo(a.value) != 0
                ? b.value.compareTo(a.value)
                : a.id.compareTo(b.id),
          );
  String share(Slice item) =>
      '${(100 * item.value / total).toStringAsFixed(1)}%';
  Duration duration(BuildContext context) =>
      settings.enabled(Option.animateCharts)
      ? Motion.chart(context)
      : Duration.zero;
  static Color _color(
    String id,
    Customization settings,
    Brightness brightness,
  ) {
    final hues = switch (settings[Option.palette]) {
      'Coastal' => const [176, 207, 245, 155, 280, 190, 225, 135],
      'Earth' => const [18, 43, 95, 352, 155, 30, 70, 330],
      _ => const [163, 253, 30, 202, 345, 88, 282, 48],
    };
    final hash = id.codeUnits.fold<int>(
      17,
      (a, b) => (31 * a + b) & 0x7fffffff,
    );
    final hue = hues[hash % hues.length] + (hash ~/ 8 % 15) - 7;
    return HSLColor.fromAHSL(
      1,
      hue % 360.0,
      .63,
      (brightness == Brightness.dark ? .64 : .44) +
          (hash ~/ 120 % 5 - 2) * .026,
    ).toColor();
  }
}
