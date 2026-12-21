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
    this.onTimePicked,
    required this.onChanged,
  });
  final DateTime selectedDate;
  final VoidCallback? onTimePicked;
  final ValueChanged<DateTime> onChanged;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('Transaction Date'),
    subtitle: Text(
      '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
    ),
    trailing: TextButton.icon(
      icon: const Icon(Iconsax.clock, size: 18),
      label: Text(TimeOfDay.fromDateTime(selectedDate).format(context)),
      onPressed: () async {
        final t = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(selectedDate),
        );
        if (t == null || !context.mounted) return;
        onTimePicked?.call();
        onChanged(
          selectedDate.copyWith(
            hour: t.hour,
            minute: t.minute,
            second: 0,
            millisecond: 0,
            microsecond: 0,
          ),
        );
      },
    ),
    onTap: () async {
      final picked = await pickTransactionDate(context, selectedDate);
      if (picked != null && context.mounted) {
        onChanged(
          selectedDate.copyWith(
            year: picked.year,
            month: picked.month,
            day: picked.day,
          ),
        );
      }
    },
  );
}
