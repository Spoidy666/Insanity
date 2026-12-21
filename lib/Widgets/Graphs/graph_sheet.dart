import 'package:flutter/material.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Theme/app_type.dart';
import '../../Theme/motion.dart';

Future<T?> graphSheet<T>(
  BuildContext context, {
  required String title,
  required Widget child,
  String? detail,
  IconData icon = Icons.insights_rounded,
  double height = .75,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: Theme.of(context).colorScheme.surface,
  sheetAnimationStyle: Motion.sheet(context),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(context.settings.number(Option.corners)),
    ),
  ),
  builder: (ctx) {
    final c = Theme.of(ctx).colorScheme;
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 8, 12),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: c.tertiary.withValues(alpha: .12),
                    foregroundColor: c.tertiary,
                    child: Icon(icon, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppType.heading,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (detail != null)
                          Text(
                            detail,
                            style: AppType.tileSubtitle.copyWith(
                              color: c.onSurfaceVariant,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  },
);

class GraphRow extends StatelessWidget {
  const GraphRow({super.key, required this.child, this.active = false});
  final Widget child;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 7),
      child: Material(
        color: active
            ? Color.alphaBlend(
                c.tertiary.withValues(alpha: .1),
                c.surfaceContainer,
              )
            : c.surfaceContainer,
        borderRadius: BorderRadius.circular(context.panelRadius),
        clipBehavior: Clip.antiAlias,
        child: ListTileTheme(
          data: ListTileTheme.of(context).copyWith(
            titleTextStyle: AppType.tileTitle.copyWith(color: c.onSurface),
            subtitleTextStyle: AppType.tileSubtitle.copyWith(
              color: c.onSurfaceVariant,
            ),
            minVerticalPadding: 10,
            horizontalTitleGap: 10,
            iconColor: c.onSurfaceVariant,
          ),
          child: child,
        ),
      ),
    );
  }
}
