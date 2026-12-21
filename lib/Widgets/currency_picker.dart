import 'package:flutter/material.dart';
import '../Bloc/currency/exchange_rates.dart';
import '../Theme/app_type.dart';
import '../Theme/motion.dart';
import 'Custom/custom_text_field.dart';

Future<String?> pickCurrency(
  BuildContext context,
  String selected,
  String label,
) => showModalBottomSheet<String>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  sheetAnimationStyle: Motion.sheet(context),
  builder: (_) => CurrencyPicker(selected: selected, label: label),
);

class CurrencyPicker extends StatefulWidget {
  const CurrencyPicker({
    super.key,
    required this.selected,
    required this.label,
  });
  final String selected, label;
  @override
  State<CurrencyPicker> createState() => _PickerState();
}

class _PickerState extends State<CurrencyPicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final matches = currencyNames.entries
        .where((e) => '${e.key} ${e.value}'.toLowerCase().contains(query))
        .toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: FractionallySizedBox(
        heightFactor: .9,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.label, style: AppType.pageTitle),
            const SizedBox(height: 12),
            TextField(
              decoration: formDecoration(
                context,
                'Search by name or code',
              ).copyWith(prefixIcon: const Icon(Icons.search)),
              onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: matches.isEmpty
                  ? const Center(child: Text('No matching currency'))
                  : ListView.builder(
                      key: ValueKey(query),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: matches.length,
                      itemBuilder: (context, i) {
                        final e = matches[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Text(e.key, style: AppType.heading),
                          title: Text(e.value),
                          selected: e.key == widget.selected,
                          selectedColor: Theme.of(context).colorScheme.tertiary,
                          trailing: e.key == widget.selected
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () => Navigator.pop(context, e.key),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
