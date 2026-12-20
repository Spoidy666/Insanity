import 'package:flutter/material.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Theme/app_type.dart';
import '../../Theme/motion.dart';
import '../../Theme/theme.dart';
import 'custom_button_one.dart';
import 'custom_text_field.dart';

Future<T?> chooseOption<T extends Object>(
  BuildContext context, {
  required String title,
  required Map<T, String> choices,
  required T? selected,
  IconData Function(T)? icon,
  Widget Function(T)? leading,
  String? confirm,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  final radius = context.settings.number(Option.corners);
  final c = Theme.of(context).colorScheme;
  final values = choices.keys.toList(growable: false);
  T? draft = selected;
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 500),
    backgroundColor: c.surface,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
    ),
    sheetAnimationStyle: Motion.sheet(context),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .83,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.onSurface.withValues(alpha: .22),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppType.pageTitle.copyWith(color: c.onSurface),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Icons.close_rounded, color: c.onSurface),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: choices.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, index) {
                      final value = values[index];
                      final active = draft == value;
                      final accent = c.tertiary;
                      return Semantics(
                        selected: active,
                        button: true,
                        child: Material(
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(radius),
                            side: active
                                ? BorderSide(
                                    color: accent.withValues(alpha: .55),
                                  )
                                : BorderSide.none,
                          ),
                          color: active
                              ? Color.alphaBlend(
                                  accent.withValues(alpha: .10),
                                  c.surfaceContainer,
                                )
                              : c.surfaceContainer,
                          child: InkWell(
                            onTap: () {
                              if (confirm == null) {
                                Navigator.pop(ctx, value);
                              } else {
                                refresh(() => draft = value);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  if (leading != null) ...[
                                    leading(value),
                                    const SizedBox(width: 12),
                                  ] else if (icon != null) ...[
                                    Icon(
                                      icon(value),
                                      size: 21,
                                      color: active
                                          ? accent
                                          : c.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Text(
                                      choices[value]!,
                                      style: AppType.tileTitle.copyWith(
                                        color: c.onSurface,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  CircleAvatar(
                                    radius: 11,
                                    backgroundColor: active
                                        ? accent
                                        : c.onSurface.withValues(alpha: .09),
                                    child: active
                                        ? Icon(
                                            Icons.check_rounded,
                                            size: 17,
                                            color: monochromeOn(accent),
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (confirm != null) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: CustomButtonOne(
                      text: confirm,
                      onTap: draft == null
                          ? null
                          : () => Navigator.pop(ctx, draft),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class ChoiceField<T extends Object> extends StatelessWidget {
  const ChoiceField({
    super.key,
    required this.title,
    required this.value,
    required this.choices,
    required this.onChanged,
    this.icon,
    this.leading,
  });
  final String title;
  final T? value;
  final Map<T, String> choices;
  final ValueChanged<T> onChanged;
  final IconData Function(T)? icon;
  final Widget Function(T)? leading;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(context.panelRadius),
        onTap: choices.isEmpty
            ? null
            : () async {
                final next = await chooseOption(
                  context,
                  title: title,
                  choices: choices,
                  selected: value,
                  icon: icon,
                  leading: leading,
                );
                if (next != null && context.mounted) onChanged(next);
              },
        child: InputDecorator(
          isEmpty: value == null,
          decoration: formDecoration(context, title, dropdown: true).copyWith(
            suffixIcon: Icon(Icons.expand_more_rounded, color: c.onSurface),
          ),
          child: Text(
            choices[value] ?? '',
            style: AppType.tileTitle.copyWith(color: c.onSurface),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

IconData choiceIcon(String value) => switch (value.toLowerCase()) {
  'cash' => Icons.payments_outlined,
  'card' => Icons.credit_card,
  'upi' => Icons.qr_code_rounded,
  'slow' => Icons.hourglass_bottom_rounded,
  'normal' => Icons.tune_rounded,
  'fast' => Icons.bolt_rounded,
  'modern' || 'individual' => Icons.crop_landscape_rounded,
  'plain' || 'minimal' => Icons.notes_rounded,
  'hidden' || 'none' => Icons.visibility_off_outlined,
  'always visible' => Icons.visibility_outlined,
  'expandable' => Icons.unfold_more_rounded,
  'day' || 'date' => Icons.today_outlined,
  'month' => Icons.calendar_month_outlined,
  'compact' => Icons.view_headline_rounded,
  'comfortable' => Icons.view_agenda_outlined,
  'grouped' => Icons.table_rows_outlined,
  'edit' => Icons.edit_outlined,
  'delete' => Icons.delete_outline,
  'details' => Icons.info_outline,
  'select' => Icons.checklist_rounded,
  'square' => Icons.square_outlined,
  'circle' => Icons.circle_outlined,
  'rounded square' => Icons.check_box_outline_blank_rounded,
  'accent' || 'red / green' || 'monochrome' => Icons.palette_outlined,
  'payment method' || 'date + method' => Icons.wallet_outlined,
  _ => Icons.category_outlined,
};
