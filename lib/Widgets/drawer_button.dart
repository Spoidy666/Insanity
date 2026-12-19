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
            height: 45,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: background,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Row(
                children: [
                  Icon(i, color: ink, size: 20),
                  const SizedBox(width: 12),
                  Text(
                    name,
                    style: TextStyle(color: ink, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter.grouped(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: InkWell(
              onTap: onTap,
              child: Container(
                height: 45,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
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
                    const SizedBox(width: 12),
                    Text(
                      name,
                      style: TextStyle(color: ink, fontWeight: FontWeight.w800),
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
