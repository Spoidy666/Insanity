import 'package:spring_autumn/Bloc/Settings/customization.dart';
import '../Custom/custom_date_picker.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import '../../Model/transaction_model.dart';
import '../../Theme/theme.dart';

class TransactionTypeSelector extends StatelessWidget {
  const TransactionTypeSelector({
    super.key,
    required this.selectedType,
    required this.onChanged,
  });
  final Type selectedType;
  final ValueChanged<Type> onChanged;
  @override
  Widget build(BuildContext context) => Center(
    child: Wrap(
      spacing: 10,
      runSpacing: 8,
      children: Type.values.map((t) {
        final isSelected = selectedType == t;

        return ChoiceChip(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          selectedColor: Theme.of(context).colorScheme.tertiary,
          checkmarkColor: Theme.of(context).colorScheme.onTertiary,
          label: Text(
            t.name[0].toUpperCase() + t.name.substring(1),
            style: TextStyle(
              color: isSelected
                  ? Theme.of(context).colorScheme.onTertiary
                  : Theme.of(context).colorScheme.tertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
          selected: isSelected,

          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.panelRadius),
            side: BorderSide(
              color: isSelected
                  ? Colors.transparent
                  : Theme.of(context).colorScheme.fieldOutline,
            ),
          ),
          onSelected: (_) => onChanged(t),
        );
      }).toList(),
    ),
  );
}

class TransactionDateField extends StatelessWidget {
  const TransactionDateField({
    super.key,
    required this.selectedDate,
    required this.onChanged,
  });
  final DateTime selectedDate;
  final ValueChanged<DateTime> onChanged;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('Transaction Date'),
    subtitle: Text(
      '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
    ),
    trailing: const Icon(Iconsax.calendar_edit),
    onTap: () async {
      final picked = await pickTransactionDate(context, selectedDate);
      if (picked != null && context.mounted) {
        onChanged(picked);
      }
    },
  );
}
