import '../../Theme/theme.dart';
import 'package:flutter/material.dart';

class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final TextInputType keyType;

  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.keyType,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      cursorColor: Theme.of(context).colorScheme.tertiary,

      keyboardType: keyType,
      controller: controller,
      decoration: formDecoration(context, label),
    );
  }
}

InputDecoration formDecoration(
  BuildContext context,
  String label, {
  bool dropdown = false,
}) {
  final colors = Theme.of(context).colorScheme;
  final muted = TextStyle(color: colors.fieldHint);
  final outline = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: colors.fieldOutline),
  );
  return InputDecoration(
    labelText: label,
    contentPadding: dropdown ? const EdgeInsets.all(14) : null,
    hintStyle: muted,
    labelStyle: muted,
    floatingLabelStyle: WidgetStateTextStyle.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? TextStyle(color: colors.tertiary)
          : muted,
    ),
    border: outline,
    enabledBorder: outline,
    focusedBorder: outline.copyWith(
      borderSide: BorderSide(color: colors.tertiary, width: 2),
    ),
  );
}
