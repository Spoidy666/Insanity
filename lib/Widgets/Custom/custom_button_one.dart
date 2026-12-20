import '../../Bloc/Settings/customization.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../Theme/app_type.dart';
import '../../Theme/glass.dart';
import '../../Theme/motion.dart';
import '../../Theme/theme.dart';

enum ButtonType { normal, danger, secondary, inline, segment }

class CustomButtonOne extends StatelessWidget {
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String text;
  final ButtonType type;
  final IconData? icon;
  final Color? foreground;
  final Widget? trailing;
  final Color? background;
  final bool selected;

  const CustomButtonOne({
    super.key,
    required this.text,
    required this.onTap,
    this.type = ButtonType.normal,
    this.icon,
    this.onLongPress,
    this.background,
    this.foreground,
    this.trailing,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final corners = context.panelRadius;
    final compact = type == ButtonType.inline || type == ButtonType.segment;
    final enabled = onTap != null || onLongPress != null;
    final base =
        background ??
        switch (type) {
          ButtonType.normal => c.secondary,
          ButtonType.danger => c.error,
          ButtonType.secondary => c.surfaceContainerHighest,
          ButtonType.inline => Colors.transparent,
          ButtonType.segment => selected ? c.surface : Colors.transparent,
        };
    final ink =
        foreground ??
        switch (type) {
          ButtonType.inline => c.tertiary,
          ButtonType.segment || ButtonType.secondary => c.onSurface,
          _ => monochromeOn(base),
        };
    final label = Text(
      text,
      textAlign: TextAlign.center,
      style: AppType.tileTitle,
    );
    final content = icon == null
        ? label
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19),
              const SizedBox(width: 7),
              Flexible(child: label),
              if (trailing != null) trailing!,
            ],
          );
    Widget buildButton(bool glass) {
      final fg = glass
          ? (type == ButtonType.danger ? c.error : c.onSurface)
          : ink;
      final radius = BorderRadius.circular(corners);
      final action = ElevatedButton(
        onPressed: onTap,
        onLongPress: onLongPress,
        style: ElevatedButton.styleFrom(
          minimumSize: Size(0, compact ? 40 : AppType.buttonHeight),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 14,
            vertical: compact ? 6 : 10,
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          backgroundColor: glass ? Colors.transparent : base,
          foregroundColor: fg,
          iconColor: fg,
          disabledBackgroundColor: c.onSurface.withValues(alpha: .07),
          disabledForegroundColor: c.onSurface.withValues(alpha: .4),
          shape: RoundedRectangleBorder(borderRadius: radius),
          animationDuration: Motion.select(context),
        ),
        child: content,
      );
      if (!glass) return action;
      return ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                colors: [
                  base.withValues(alpha: .25),
                  base.withValues(alpha: .10),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: base.withValues(alpha: .5)),
            ),
            child: action,
          ),
        ),
      );
    }

    if (!enabled) return buildButton(false);
    return PressFeedback(
      child: compact
          ? buildButton(false)
          : ValueListenableBuilder<GlassConfig>(
              valueListenable: glassConfig,
              builder: (_, config, _) => buildButton(config.button),
            ),
    );
  }
}
