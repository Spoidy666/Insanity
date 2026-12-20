import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/theme.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:spring_autumn/Theme/glass.dart';

class CustomIconButtonOne extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;
  final bool isActive;

  const CustomIconButtonOne({
    super.key,
    required this.icon,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = isActive ? scheme.tertiary : scheme.surfaceContainer;
    final ink = monochromeOn(background);

    return ValueListenableBuilder<GlassConfig>(
      valueListenable: glassConfig,
      builder: (context, config, _) {
        final isGlass = config.button;

        if (!isGlass) {
          return ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: background,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(context.panelRadius),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: onTap,
            child: Icon(icon, size: 25, color: ink),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(context.panelRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: InkWell(
              onTap: onTap,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(context.panelRadius),
                  color: isActive ? background : null,
                  gradient: isActive
                      ? null
                      : LinearGradient(
                          colors: [
                            scheme.surfaceContainer.withValues(alpha: .08),
                            Colors.white.withValues(alpha: .03),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                  border: Border.all(
                    color: isActive ? background : ink.withValues(alpha: .12),
                  ),
                ),
                child: Center(child: Icon(icon, size: 25, color: ink)),
              ),
            ),
          ),
        );
      },
    );
  }
}
