import 'package:flutter/material.dart';

class CustomFloatingActionButton extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;

  const CustomFloatingActionButton({
    super.key,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final fab = Theme.of(context).floatingActionButtonTheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 65,
        width: 65,

        decoration: BoxDecoration(
          color: fab.backgroundColor ?? colorScheme.surface,
          shape: BoxShape.rectangle,

          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            icon,
            color: fab.foregroundColor ?? colorScheme.tertiary,
            size: 32,
          ),
        ),
      ),
    );
  }
}
