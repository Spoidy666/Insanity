import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Bloc/transactions/transaction_bloc.dart';
import '../../Bloc/transactions/transaction_state.dart';
import '../../Database/ledger_queries.dart';
import '../../Theme/app_type.dart';
import '../../Theme/motion.dart';
import '../Custom/custom_button_one.dart';
import '../default_payment_method.dart';

class LedgerFilterButton extends StatelessWidget {
  const LedgerFilterButton({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final LedgerFilter value;
  final ValueChanged<LedgerFilter> onChanged;

  Future<void> open(BuildContext context) async {
    final state = context.read<TransactionBloc>().state;
    final names = state is TransactionLoaded
        ? state.categoryMap
        : const <String, String>{};
    final items = names.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    final categories = {...value.categoryIds}, methods = {...value.methods};
    final result = await showModalBottomSheet<LedgerFilter>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      sheetAnimationStyle: Motion.sheet(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.settings.number(Option.corners)),
        ),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          Widget chip(Set<String> selection, String id, String text) =>
              FilterChip(
                label: Text(text),
                selected: selection.contains(id),
                onSelected: (yes) => refresh(() {
                  if (yes) {
                    selection.add(id);
                  } else {
                    selection.remove(id);
                  }
                }),
              );
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * .76,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Filters', style: AppType.pageTitle),
                        ),
                        TextButton(
                          onPressed: () => refresh(() {
                            categories.clear();
                            methods.clear();
                          }),
                          child: const Text('Clear all'),
                        ),
                      ],
                    ),
                    const Text(
                      'Leave a section empty to include all options.',
                      style: AppType.tileSubtitle,
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Payment method',
                              style: AppType.tileTitle,
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final m in methodLabels.entries)
                                  chip(methods, m.key.name, m.value),
                              ],
                            ),
                            const Divider(height: 26),
                            const Text('Categories', style: AppType.tileTitle),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final item in items)
                                  chip(categories, item.key, item.value),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    CustomButtonOne(
                      text: 'Apply filters',
                      onTap: () => Navigator.pop(
                        ctx,
                        LedgerFilter(
                          categoryIds: Set.unmodifiable(categories),
                          methods: Set.unmodifiable(methods),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (context.mounted && result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: 'Filters',
      onPressed: () => open(context),
      onLongPress: () => onChanged(const LedgerFilter()),
      icon: Badge(
        isLabelVisible: value.count > 0,
        label: Text(value.count.toString()),
        backgroundColor: c.tertiary,
        textColor: c.onTertiary,
        child: Icon(
          Icons.tune_rounded,
          color: value.count > 0 ? c.tertiary : c.onSurface,
        ),
      ),
    );
  }
}
