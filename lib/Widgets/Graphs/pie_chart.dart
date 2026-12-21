import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Theme/theme.dart';
import '../../Theme/app_type.dart';
import 'chart_model.dart';

class CategoryDonut extends StatefulWidget {
  const CategoryDonut({
    super.key,
    required this.data,
    required this.format,
    required this.label,
  });
  final ChartModel data;
  final NumberFormat format;
  final String label;
  @override
  State<CategoryDonut> createState() => _DonutState();
}

class _DonutState extends State<CategoryDonut> {
  String? selected;
  @override
  Widget build(BuildContext context) {
    final model = widget.data;
    final slices = model.slices;
    final active = slices.where((s) => s.id == selected).firstOrNull;
    return LayoutBuilder(
      builder: (context, box) {
        final r = math.min(box.maxWidth, box.maxHeight) / 2 - 9;
        final width =
            r *
            switch (model.settings[Option.thickness]) {
              'Slim' => .23,
              'Bold' => .44,
              _ => .34,
            };
        final hole = r - width;
        return Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            PieChart(
              PieChartData(
                centerSpaceRadius: hole,
                sectionsSpace: slices.length > 24 ? 0 : 2,
                startDegreeOffset: -90,
                pieTouchData: PieTouchData(
                  touchCallback: (event, response) {
                    if (event is! FlTapUpEvent) return;
                    final i =
                        response?.touchedSection?.touchedSectionIndex ?? -1;
                    final id = i < 0 || i >= slices.length
                        ? null
                        : slices[i].id;
                    setState(() => selected = id == selected ? null : id);
                  },
                ),
                sections: [
                  for (final item in slices)
                    PieChartSectionData(
                      value: item.value,
                      radius: width + (active == item ? 7 : 0),
                      color: active == null || active == item
                          ? item.color
                          : item.color.withValues(alpha: .34),
                      showTitle:
                          model.settings.enabled(Option.percentages) &&
                          item.value / model.total > .105 &&
                          width >= 24 &&
                          active == null,
                      title: '${(item.value / model.total * 100).round()}%',
                      titleStyle: TextStyle(
                        fontSize: width < 30 ? 9 : 11,
                        fontWeight: FontWeight.bold,
                        color: monochromeOn(item.color),
                      ),
                    ),
                ],
              ),
              duration: model.duration(context),
            ),
            IgnorePointer(
              child: Center(
                child: SizedBox(
                  width: hole * 1.72,
                  height: hole * 1.2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          active?.name ?? widget.label,
                          style: AppType.tileSubtitle,
                        ),
                        Text(
                          widget.format.format(active?.value ?? model.total),
                          style: AppType.pageTitle.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (active != null)
                          Text(model.share(active), style: AppType.tileTitle),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
