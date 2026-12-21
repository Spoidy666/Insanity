import 'package:iconsax/iconsax.dart';
import '../Widgets/Graphs/graph_layout.dart';
import 'package:spring_autumn/Widgets/Custom/custom_toggle.dart';
import 'customization_preview.dart';
import 'package:spring_autumn/Widgets/Custom/settings_panel.dart';
import 'package:spring_autumn/Widgets/Custom/choice_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../Bloc/Settings/customization.dart';
import '../Bloc/Settings/font_size.dart';
import '../Bloc/theme_state.dart';
import '../Pages/main_page.dart';
import '../Theme/app_type.dart';
import '../Theme/glass.dart';

import '../Widgets/Custom/custom_button_one.dart';
import '../Widgets/Custom/font_size_slider.dart';
import '../Widgets/color_picker_wheel.dart';

class CustomizationPage extends StatelessWidget {
  const CustomizationPage({super.key, required this.navigate});
  final ValueChanged<OverlayPage> navigate;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final theme = context.watch<ThemeBloc>().state;
    const modes = {
      ThemeMode.system: 'System',
      ThemeMode.light: 'Light',
      ThemeMode.dark: 'Dark',
    };
    final prefs = context.watchSection(Section.appearance);
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
        children: [
          const SettingsHeading('Appearance'),
          SettingsPanel(
            children: [
              SettingsRow(
                icon: Icons.brightness_6_outlined,
                title: 'Theme mode',
                value: modes[theme.mode],
                onTap: () async {
                  final mode = await chooseOption<ThemeMode>(
                    context,
                    title: 'Theme mode',
                    choices: modes,
                    selected: theme.mode,
                    icon: (m) => switch (m) {
                      ThemeMode.system => Icons.brightness_auto_outlined,
                      ThemeMode.light => Icons.light_mode_outlined,
                      ThemeMode.dark => Icons.dark_mode_outlined,
                    },
                  );
                  if (mode != null && context.mounted)
                    context.read<ThemeBloc>().add(SetThemeMode(mode));
                },
              ),
              SettingsRow(
                icon: Icons.palette_outlined,
                title: 'Accent color',
                swatch: c.tertiary,
                onTap: () => showColorPicker(context),
              ),
              SettingsRow(
                icon: Icons.blur_on,
                title: 'Glass theme',
                onTap: () => navigate(OverlayPage.glass),
              ),
            ],
          ),
          const SettingsHeading('Style and motion'),
          SettingsPanel(
            children: [
              const FontSizeSlider(),
              for (final o in Option.values.where(
                (o) => o.section == Section.appearance,
              ))
                _Control(option: o, value: prefs[o]),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: CustomButtonOne(
              text: 'Reset appearance',
              type: ButtonType.inline,
              onTap: () => _reset(context, Section.appearance),
            ),
          ),
          const SettingsHeading('Layout'),
          SettingsPanel(
            children: [
              for (final (page, icon) in [
                (OverlayPage.dashboard, Iconsax.home_2),
                (OverlayPage.tiles, Icons.view_agenda_outlined),
                (OverlayPage.charts, Icons.donut_large_rounded),
                (OverlayPage.grouping, Icons.calendar_month_outlined),
                (OverlayPage.gestures, Icons.swipe_outlined),
              ])
                SettingsRow(
                  icon: icon,
                  title: page.label,
                  onTap: () => navigate(page),
                ),
            ],
          ),
          const SizedBox(height: 20),
          CustomButtonOne(
            text: 'Reset all customization',
            type: ButtonType.secondary,
            onTap: () => _reset(context, null),
          ),
        ],
      ),
    );
  }
}

class SectionPage extends StatelessWidget {
  const SectionPage({super.key, required this.section});
  final Section section;
  @override
  Widget build(BuildContext context) {
    final p = context.watchSection(section);
    final preview = CustomizationPreview(section: section, options: p);
    final short = MediaQuery.sizeOf(context).height < 500;
    final content = ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
      children: [
        if (short) preview,
        if (section == Section.charts) ...[
          SettingsPanel(
            children: [
              SettingsRow(
                icon: Icons.tune_rounded,
                title: 'Arrange graphs',
                onTap: () => editGraphs(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (section == Section.gestures)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Swipe a transaction halfway to trigger its action. Deleting always asks for confirmation.',
            ),
          ),
        SettingsPanel(
          children: [
            for (final option in Option.values.where(
              (o) => o.section == section && p.shows(o),
            ))
              _Control(option: option, value: p[option]),
          ],
        ),
        const SizedBox(height: 16),
        CustomButtonOne(
          text: 'Reset section',
          type: ButtonType.secondary,
          onTap: () => _reset(context, section),
        ),
      ],
    );
    return Scaffold(
      body: !short
          ? Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .40,
                  ),
                  child: SingleChildScrollView(primary: false, child: preview),
                ),
                Expanded(child: content),
              ],
            )
          : content,
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({required this.option, required this.value});
  final Option option;
  final Object value;
  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CustomizationCubit>();
    final c = Theme.of(context).colorScheme;
    final current = value;
    if (current is bool) {
      return CustomToggle(
        title: Text(option.label),
        value: current,
        accent: c.tertiary,
        onChanged: (v) => cubit.update(option, v),
      );
    }
    if (current is int) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: Column(
          children: [
            Row(
              children: [
                if (option == Option.corners) ...[
                  const SettingsIcon(Icons.rounded_corner),
                  const SizedBox(width: 12),
                ],
                Expanded(child: Text(option.label, style: AppType.tileTitle)),
                Text(
                  '$value px',
                  style: AppType.tileSubtitle.copyWith(
                    color: c.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Slider(
              value: current.toDouble(),
              min: 0,
              max: option.maximum.toDouble(),
              divisions: option.maximum,
              activeColor: c.tertiary,
              onChanged: (v) => cubit.update(option, v.round(), save: false),
              onChangeEnd: (_) => cubit.persist(),
            ),
          ],
        ),
      );
    }
    return SettingsRow(
      icon: option == Option.speed ? Icons.speed_rounded : null,
      title: option.label,
      value: current as String,
      onTap: () async {
        final result = await chooseOption<String>(
          context,
          title: option.label,
          selected: current,
          choices: {for (final value in option.choices) value: value},
          icon: choiceIcon,
        );
        if (result != null && context.mounted) cubit.update(option, result);
      },
    );
  }
}

Future<bool> _confirm(BuildContext context, String title, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          CustomButtonOne(
            text: 'Cancel',
            type: ButtonType.secondary,
            onTap: () => Navigator.pop(ctx, false),
          ),
          CustomButtonOne(
            text: 'Confirm',
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    ) ??
    false;

Future<void> _reset(BuildContext context, Section? section) async {
  final appearance = section == null || section == Section.appearance;
  if (!await _confirm(
        context,
        section == null ? 'Reset all customization?' : 'Reset this section?',
        appearance
            ? 'Restores system theme mode, default colors, glass settings, font size and layout. Your transactions are kept.'
            : 'Restores the default options for this section. Your transactions are kept.',
      ) ||
      !context.mounted)
    return;
  context.read<CustomizationCubit>().reset(section);
  if (appearance) {
    context.read<FontSizeCubit>().save(100);
    context.read<ThemeBloc>()
      ..add(const SetThemeMode(ThemeMode.system))
      ..add(const ApplyPalette(ThemeState.defaults, true));
    glassConfig.value = defaultGlassConfig;
    await saveGlassConfig(glassConfig.value);
  }
}
