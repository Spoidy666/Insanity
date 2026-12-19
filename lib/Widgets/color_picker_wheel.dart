import '../Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../Bloc/theme_state.dart';

const _recentKey = 'recentAccentColors';
const _palette = {
  0xffef566c: 'Watermelon',
  0xffff7856: 'Coral',
  0xffffa333: 'Apricot',
  0xffefc448: 'Honey',
  0xffa6ce46: 'Lime',
  0xff42b975: 'Meadow',
  0xff18b69f: 'Lagoon',
  0xff20b9d5: 'Glacier',
  0xff2196f3: 'Sky',
  0xff486bea: 'Cobalt',
  0xff7864ee: 'Iris',
  0xffaf6def: 'Orchid',
  0xffea72ba: 'Peony',
  0xffba547d: 'Mulberry',
  0xffb77e61: 'Clay',
  0xff929db0: 'Mist',
  0xff586779: 'Slate',
  0xff252832: 'Graphite',
};

String _hex(Color color) =>
    color.toARGB32().toRadixString(16).substring(2).toUpperCase();
Color _ink(Color color) =>
    color.computeLuminance() > .179 ? Colors.black : Colors.white;

Future<void> showColorPicker(BuildContext context) async {
  final bloc = context.read<ThemeBloc>();
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  final recent = (prefs.getStringList(_recentKey) ?? [])
      .map(int.tryParse)
      .whereType<int>()
      .where((v) => v >= 0xff000000 && v <= 0xffffffff)
      .take(6)
      .toList();
  final result = await showModalBottomSheet<ApplyPalette>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor:
        Theme.of(context).bottomSheetTheme.modalBackgroundColor ??
        (Theme.of(context).brightness == Brightness.dark
            ? const Color(0xff161618)
            : Theme.of(context).colorScheme.surface),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => AccentPickerSheet(
      initial: bloc.state.current,
      linked: bloc.state.linked,
      recent: recent,
    ),
  );
  if (result == null || bloc.isClosed) return;
  bloc.add(result);
  if (!result.settings.enabled) return;
  final history = {result.settings.seed.toARGB32(), ...recent}.take(6);
  await prefs.setStringList(
    _recentKey,
    history.map((v) => v.toString()).toList(),
  );
}

class AccentPickerSheet extends StatefulWidget {
  const AccentPickerSheet({
    super.key,
    required this.initial,
    required this.linked,
    this.recent = const [],
  });
  final PaletteSettings initial;
  final bool linked;
  final List<int> recent;
  @override
  State<AccentPickerSheet> createState() => _AccentPickerSheetState();
}

class _AccentPickerSheetState extends State<AccentPickerSheet> {
  late HSVColor hsv = HSVColor.fromColor(widget.initial.seed);
  late bool enabled = widget.initial.enabled;
  late bool linked = widget.linked;
  late bool black = widget.initial.black;
  late double tint = widget.initial.tint;
  PaletteSettings get draft =>
      (seed: hsv.toColor(), enabled: enabled, tint: tint, black: black);
  bool custom = false;

  void select(HSVColor next) => setState(() {
    hsv = next;
    enabled = true;
  });

  Future<void> editHex() async {
    final value = await showDialog<Color>(
      context: context,
      builder: (_) => _HexDialog(
        initial: enabled
            ? hsv.toColor()
            : Theme.of(context).colorScheme.onSurface,
      ),
    );
    if (mounted && value != null) select(HSVColor.fromColor(value));
  }

  Widget swatches(List<int> colors) => LayoutBuilder(
    builder: (context, box) {
      final columns = (box.maxWidth / 46).floor().clamp(3, 6);
      return Wrap(
        runSpacing: 4,
        children: [
          for (final value in colors)
            SizedBox(
              width: box.maxWidth / columns,
              height: 50,
              child: Builder(
                builder: (_) {
                  final color = Color(value);
                  final selected = enabled && hsv.toColor().toARGB32() == value;
                  return Semantics(
                    selected: selected,
                    child: IconButton(
                      tooltip: _palette[value] ?? '#${_hex(color)}',
                      onPressed: () => select(HSVColor.fromColor(color)),
                      padding: EdgeInsets.zero,
                      icon: Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            width: 2,
                            color: selected
                                ? Theme.of(context).colorScheme.onSurface
                                : Colors.transparent,
                          ),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color,
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).dividerColor.withValues(alpha: .15),
                            ),
                          ),
                          child: selected
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 22,
                                  color: _ink(color),
                                )
                              : null,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = enabled ? hsv.toColor() : scheme.onSurface;
    final fill = Color.alphaBlend(
      scheme.onSurface.withValues(alpha: .08),
      scheme.surface,
    );
    final dark = scheme.brightness == Brightness.dark;
    final preview = InsanityTheme.colors(dark, draft);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurface.withValues(alpha: .22),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Accent color',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    _AccentSample(
                      color: accent,
                      label: enabled
                          ? (_palette[accent.toARGB32()] ?? 'Custom')
                          : 'Default',
                      onEdit: editHex,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          for (final tab in [false, true])
                            Expanded(
                              child: Semantics(
                                selected: tab == custom,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor: scheme.onSurface,
                                    backgroundColor: tab == custom
                                        ? scheme.surface
                                        : Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: () => setState(() {
                                    custom = tab;
                                    if (tab) enabled = true;
                                  }),
                                  child: Text(
                                    tab ? 'Custom' : 'Presets',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (custom) ...[
                      Center(
                        child: SizedBox.square(
                          dimension: 190,
                          child: ColorPickerArea(
                            hsv,
                            select,
                            PaletteType.hueWheel,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final saturation in [true, false])
                        Row(
                          children: [
                            Text(saturation ? 'Saturation' : 'Brightness'),
                            Expanded(
                              child: Slider(
                                value: saturation ? hsv.saturation : hsv.value,
                                activeColor: hsv.withValue(.86).toColor(),
                                inactiveColor: fill,
                                onChanged: (v) => select(
                                  saturation
                                      ? hsv.withSaturation(v)
                                      : hsv.withValue(v),
                                ),
                              ),
                            ),
                            Text(
                              '${((saturation ? hsv.saturation : hsv.value) * 100).round()}%',
                            ),
                          ],
                        ),
                    ] else ...[
                      swatches(_palette.keys.toList()),
                      if (widget.recent.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text(
                          'Recently used',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        swatches(widget.recent),
                      ],
                    ],
                    if (enabled) ...[
                      const SizedBox(height: 12),
                      _ThemePreview(colors: preview),
                      Row(
                        children: [
                          const Text('Surface tint'),
                          Expanded(
                            child: Slider(
                              value: tint,
                              activeColor: preview.tertiary,
                              inactiveColor: fill,
                              onChanged: (value) =>
                                  setState(() => tint = value),
                            ),
                          ),
                          Text('${(tint * 100).round()}%'),
                        ],
                      ),
                      if (dark)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('AMOLED black'),
                          activeThumbColor: preview.tertiary,
                          value: black,
                          onChanged: (value) => setState(() => black = value),
                        ),
                    ],
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Link light and dark colors'),
                      activeThumbColor: preview.tertiary,
                      subtitle: Text(
                        linked
                            ? 'Apply to both modes'
                            : dark
                            ? 'Editing dark mode only'
                            : 'Editing light mode only',
                      ),
                      value: linked,
                      onChanged: (value) => setState(() => linked = value),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                TextButton(
                  onPressed: enabled
                      ? () => setState(() {
                          enabled = false;
                          custom = false;
                        })
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                  ),
                  child: const Text('Use default'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: _ink(accent),
                      minimumSize: const Size(0, 50),
                      side: BorderSide(
                        color: scheme.onSurface.withValues(alpha: .15),
                      ),
                    ),
                    onPressed: () =>
                        Navigator.pop(context, ApplyPalette(draft, linked)),
                    child: const Text(
                      'Apply',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.colors});
  final ColorScheme colors;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: colors.outlineVariant),
    ),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Theme preview',
                style: TextStyle(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: colors.tertiary,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.local_cafe_outlined, color: colors.tertiary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Coffee',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '− 120',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: colors.expense,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AccentSample extends StatelessWidget {
  const _AccentSample({
    required this.color,
    required this.label,
    required this.onEdit,
  });
  final Color color;
  final String label;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) {
    final ink = _ink(color);
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ink,
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '#${_hex(color)}',
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: ink,
                          semanticLabel: 'Edit hex color',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ExcludeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final height in [22, 36, 28, 48, 40, 62, 52])
                      Container(
                        width: 9,
                        height: height.toDouble(),
                        margin: const EdgeInsets.only(left: 5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: ink.withValues(
                            alpha: height == 62 ? .92 : .22 + height / 180,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HexDialog extends StatefulWidget {
  const _HexDialog({required this.initial});
  final Color initial;
  @override
  State<_HexDialog> createState() => _HexDialogState();
}

class _HexDialogState extends State<_HexDialog> {
  late String hex = _hex(widget.initial);
  void submit() {
    if (hex.length == 6)
      Navigator.pop(context, Color(0xff000000 | int.parse(hex, radix: 16)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: scheme.surface,
      title: const Text('Hex color'),
      content: TextFormField(
        autofocus: true,
        initialValue: _hex(widget.initial),
        maxLength: 6,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[a-fA-F0-9]')),
        ],
        decoration: const InputDecoration(prefixText: '#', hintText: 'RRGGBB'),
        onChanged: (v) => setState(() => hex = v),
        onFieldSubmitted: (_) => submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: scheme.onSurface),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: hex.length == 6 ? submit : null,
          style: TextButton.styleFrom(foregroundColor: scheme.onSurface),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
