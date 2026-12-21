import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:spring_autumn/Theme/theme.dart';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:spring_autumn/Theme/glass.dart';

class CustomDrawerButton extends StatelessWidget {
  final String name;
  final VoidCallback onTap;
  final IconData i;
  final bool isActive;

  const CustomDrawerButton({
    super.key,
    required this.name,
    required this.onTap,
    required this.i,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = isActive ? scheme.tertiary : scheme.surfaceContainer;
    final ink = monochromeOn(background);

    return ValueListenableBuilder<GlassConfig>(
      valueListenable: glassConfig,
      builder: (context, config, _) {
        final isGlass = config.drawer;

        if (!isGlass) {
          return SizedBox(
            width: double.infinity,
            height: 43,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: background,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.panelRadius),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Icon(i, color: ink, size: 20),
                  const SizedBox(width: 7),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name,
                        style: AppType.tileTitle.copyWith(color: ink),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(context.panelRadius),
          child: BackdropFilter.grouped(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: InkWell(
              onTap: onTap,
              child: Container(
                height: 45,
                padding: const EdgeInsets.symmetric(horizontal: 12),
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
                child: Row(
                  children: [
                    Icon(i, color: ink, size: 20),

                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          name,
                          style: AppType.tileTitle.copyWith(color: ink),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
