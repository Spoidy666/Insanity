import 'package:flutter/material.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Theme/app_type.dart';

class SettingsPanel extends StatelessWidget {
  const SettingsPanel({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Material(
      color: c.surfaceContainer,
      borderRadius: BorderRadius.circular(context.panelRadius),
      clipBehavior: Clip.antiAlias,
      child: ListTileTheme(
        data: theme.listTileTheme.copyWith(
          minTileHeight: 56,
          iconColor: c.onSurfaceVariant,
          minVerticalPadding: 6,
          horizontalTitleGap: 12,
          minLeadingWidth: 32,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          titleAlignment: ListTileTitleAlignment.center,
          titleTextStyle: AppType.tileTitle.copyWith(color: c.onSurface),
          subtitleTextStyle: AppType.tileSubtitle.copyWith(
            color: c.onSurfaceVariant,
          ),
        ),
        child: Column(
          children: [
            for (int i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 14,
                  endIndent: 14,
                  color: c.onSurface.withValues(alpha: .08),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class SettingsHeading extends StatelessWidget {
  const SettingsHeading(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(5, 18, 5, 9),
    child: Text(
      label,
      style: AppType.tileTitle.copyWith(
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class SettingsIcon extends StatelessWidget {
  const SettingsIcon(this.icon, {super.key, this.danger = false});
  final IconData icon;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = danger ? c.error : c.tertiary;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: ink.withValues(alpha: .085),
        borderRadius: BorderRadius.circular(context.panelRadius.clamp(0, 10)),
      ),
      child: Icon(icon, size: 19, color: ink),
    );
  }
}

// Keep long values inside the title area so accessibility text can grow.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.icon,
    this.value,
    this.onTap,
    this.danger = false,
    this.swatch,
  });
  final String title;
  final String? value;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool danger;
  final Color? swatch;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final label = Text(
      title,
      style: AppType.tileTitle.copyWith(color: danger ? c.error : c.onSurface),
    );
    final detail = Text(
      value ?? '',
      style: AppType.tileSubtitle.copyWith(color: c.onSurfaceVariant),
    );
    return ListTile(
      leading: icon == null ? null : SettingsIcon(icon!, danger: danger),
      title: value == null
          ? label
          : Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 2,
              children: [label, detail],
            ),
      trailing: onTap == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (swatch != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: CircleAvatar(radius: 9, backgroundColor: swatch),
                  ),
                Icon(
                  value == null
                      ? Icons.chevron_right_rounded
                      : Icons.expand_more_rounded,
                  size: 20,
                  color: c.onSurfaceVariant,
                ),
              ],
            ),
      onTap: onTap,
    );
  }
}
