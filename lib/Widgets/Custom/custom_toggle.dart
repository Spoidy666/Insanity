import 'package:flutter/material.dart';
import '../../Theme/motion.dart';
import '../../Theme/theme.dart';

/// The whole row is one accessible switch with a draggable indicator.
class CustomToggle extends StatelessWidget {
  const CustomToggle({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.leading,
    this.contentPadding,
    this.accent,
  });
  final Widget title;
  final Widget? subtitle, leading;
  final bool value;
  final ValueChanged<bool> onChanged;
  final EdgeInsetsGeometry? contentPadding;
  final Color? accent;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final active = accent ?? c.tertiary;
    final thumb = value ? monochromeOn(active) : c.onSurfaceVariant;
    final duration = Motion.select(context);
    void toggle() => onChanged(!value);
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: ListTile(
          contentPadding: contentPadding,
          leading: leading,
          title: title,
          subtitle: subtitle,
          onTap: toggle,
          trailing: GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragEnd: (details) {
              final dx = details.primaryVelocity ?? 0;
              if (dx.abs() < 60) {
                toggle();
                return;
              }
              final next =
                  (dx > 0) == (Directionality.of(context) == TextDirection.ltr);
              if (next != value) onChanged(next);
            },
            child: AnimatedContainer(
              duration: duration,
              curve: Motion.ease,
              width: 46,
              height: 26,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? active : c.onSurface.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(16),
              ),
              child: AnimatedAlign(
                duration: duration,
                curve: Motion.ease,
                alignment: value
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: AnimatedContainer(
                  duration: duration,
                  curve: Motion.ease,
                  width: value ? 20 : 16,
                  height: value ? 20 : 16,
                  decoration: BoxDecoration(
                    color: thumb,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    value ? Icons.check_rounded : Icons.remove_rounded,
                    size: 14,
                    color: value ? active : monochromeOn(thumb),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
