import 'settings_panel.dart';
import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/Settings/font_size.dart';
import '../../Theme/app_type.dart';
import '../../Theme/theme.dart';

class FontSizeSlider extends StatelessWidget {
  const FontSizeSlider({super.key});

  @override
  Widget build(BuildContext context) {
    final font = context.read<FontSizeCubit>();
    final value = context.watch<FontSizeCubit>().state;
    final c = Theme.of(context).colorScheme;
    final ink = monochromeOn(c.tertiary);
    String percent(double v) => '${v.round()}%';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Column(
        children: [
          Row(
            children: [
              const SettingsIcon(Icons.format_size_rounded),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Font size', style: AppType.tileTitle),
              ),
              Tooltip(
                message: 'Reset to 100%',
                child: InkWell(
                  onTap: () => font.save(100),
                  borderRadius: BorderRadius.circular(context.panelRadius),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: c.tertiary.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(context.panelRadius),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(percent(value), style: AppType.tileTitle),
                        const SizedBox(width: 6),
                        const Icon(Icons.restart_alt_rounded, size: 17),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const ExcludeSemantics(
                child: Text('A', style: AppType.tileSubtitle),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 12,
                    trackShape: const RoundedRectSliderTrackShape(),
                    activeTrackColor: c.tertiary,
                    inactiveTrackColor: c.onSurface.withValues(alpha: .12),
                    activeTickMarkColor: ink.withValues(alpha: .7),
                    inactiveTickMarkColor: c.onSurface.withValues(alpha: .45),
                    tickMarkShape: const RoundSliderTickMarkShape(
                      tickMarkRadius: 2,
                    ),
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 11,
                      elevation: 1,
                      pressedElevation: 2,
                    ),
                    thumbColor: c.tertiary,
                    overlayColor: c.tertiary.withValues(alpha: .10),
                    showValueIndicator: ShowValueIndicator.never,
                  ),
                  child: Slider(
                    min: FontSizeCubit.minimum,
                    max: FontSizeCubit.maximum,
                    divisions:
                        ((FontSizeCubit.maximum - FontSizeCubit.minimum) / 5)
                            .round(),
                    value: value,
                    onChanged: font.update,
                    onChangeEnd: font.save,
                    semanticFormatterCallback: percent,
                  ),
                ),
              ),
              const ExcludeSemantics(
                child: Text('A', style: AppType.pageTitle),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
