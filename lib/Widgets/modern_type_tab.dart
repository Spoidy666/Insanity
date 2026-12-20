import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../Model/transaction_model.dart';
import '../Theme/motion.dart';

class TypeToggleTab extends StatelessWidget {
  final Type selected;
  final ValueChanged<Type> onChanged;
  const TypeToggleTab({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(context.panelRadius);
    return Container(
      height: 44,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: radius,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            alignment: selected.index == 0
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            duration: Motion.select(context),
            curve: Motion.ease,
            child: FractionallySizedBox(
              widthFactor: .5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.tertiary,
                  borderRadius: radius,
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final type in Type.values)
                Expanded(
                  child: Semantics(
                    selected: selected == type,
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (selected != type) {
                          if (context.settings.enabled(Option.haptics))
                            HapticFeedback.selectionClick();
                          onChanged(type);
                        }
                      },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: Motion.select(context),
                          style: Theme.of(context).textTheme.labelLarge!
                              .copyWith(
                                color: selected == type
                                    ? c.onTertiary
                                    : c.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                          child: Text(
                            type.name[0].toUpperCase() + type.name.substring(1),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
