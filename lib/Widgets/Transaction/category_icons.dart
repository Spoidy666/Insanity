import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Bloc/transactions/transaction__event.dart';
import '../../Bloc/transactions/transaction_bloc.dart';
import '../../Database/database_helper.dart';
import '../../Theme/app_type.dart';
import '../../Theme/motion.dart';
import '../Custom/category_badge.dart';
import '../Custom/choice_sheet.dart';
import '../Custom/custom_button_one.dart';
import '../Custom/custom_snackbar.dart';

class CategoryIconGrid extends StatelessWidget {
  const CategoryIconGrid({
    super.key,
    required this.name,
    required this.selected,
    required this.onChanged,
  });
  final String name;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(context.panelRadius);
    final automatic = !CategoryBadge.icons.containsKey(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CategoryBadge(
            name: name,
            options: context.watchSection(Section.tiles),
            size: 38,
          ),
          title: const Text('Automatic'),
          subtitle: const Text('Use the first letter'),
          trailing: Icon(
            automatic ? Icons.check_circle_rounded : Icons.circle_outlined,
            color: automatic ? c.tertiary : c.onSurfaceVariant,
          ),
          onTap: () => onChanged(null),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in CategoryBadge.icons.entries)
              Semantics(
                selected: selected == entry.key,
                child: Material(
                  borderRadius: radius,
                  color: selected == entry.key
                      ? c.tertiary
                      : c.surfaceContainer,
                  child: IconButton(
                    tooltip:
                        entry.key[0].toUpperCase() + entry.key.substring(1),
                    style: IconButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: radius),
                    ),
                    icon: Icon(
                      entry.value,
                      color: selected == entry.key ? c.onTertiary : c.onSurface,
                    ),
                    onPressed: () => onChanged(entry.key),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

Future<void> manageCategoryIcons(BuildContext context) async {
  final rows = await getAllCategories();
  if (!context.mounted) return;
  if (rows.isEmpty) {
    CustomSnackbar.show(
      context,
      message: 'Create a category in Add Transaction first.',
    );
    return;
  }
  final byId = {for (final row in rows) row['id'] as String: row};
  final options = context.settings;
  final id = await chooseOption<String>(
    context,
    title: 'Category icons',
    choices: {
      for (final row in rows) row['id'] as String: row['name'] as String,
    },
    selected: null,
    leading: (id) {
      final row = byId[id]!;
      return CategoryBadge(
        name: row['name'] as String,
        iconKey: row['icon_key'] as String?,
        options: options,
        size: 32,
      );
    },
  );
  if (id != null && context.mounted) await editIcon(context, byId[id]!);
}

Future<bool> editIcon(BuildContext context, Map<String, Object?> row) async {
  final id = row['id'] as String;
  final name = row['name'] as String;
  var draft = row['icon_key'] as String?;
  final save = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    sheetAnimationStyle: Motion.sheet(context),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Icon for $name', style: AppType.pageTitle),
              const SizedBox(height: 4),
              const Text(
                'Applies to every transaction in this category.',
                style: AppType.tileSubtitle,
              ),
              CategoryIconGrid(
                name: name,
                selected: draft,
                onChanged: (key) => refresh(() => draft = key),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: CustomButtonOne(
                  text: 'Save icon',
                  onTap: () => Navigator.pop(ctx, true),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (save != true || !context.mounted || draft == row['icon_key'])
    return false;
  final bloc = context.read<TransactionBloc>();
  try {
    await updateCategoryIcon(id, draft);
    if (!bloc.isClosed) bloc.add(CategoryIconChanged(id, draft));
    return true;
  } catch (_) {
    if (context.mounted)
      CustomSnackbar.show(
        context,
        message: 'Could not update the icon',
        type: SnackbarType.error,
      );
    return false;
  }
}

class CategoryField extends StatelessWidget {
  const CategoryField({
    super.key,
    required this.rows,
    required this.selected,
    required this.onChanged,
    required this.reload,
  });
  final List<Map<String, Object?>> rows;
  final String? selected;
  final ValueChanged<String> onChanged;
  final Future<void> Function() reload;
  @override
  Widget build(BuildContext context) {
    final byId = {for (final row in rows) row['id'] as String: row};
    final current = byId[selected];
    final p = context.watchSection(Section.tiles);
    Widget badge(String id) => CategoryBadge(
      name: byId[id]!['name'] as String,
      iconKey: byId[id]!['icon_key'] as String?,
      options: p,
      size: 30,
    );
    return Row(
      children: [
        Expanded(
          child: ChoiceField<String>(
            title: 'Category',
            value: selected,
            choices: {
              for (final row in rows)
                row['id'] as String: row['name'] as String,
            },
            leading: badge,
            onChanged: onChanged,
          ),
        ),
        if (current != null)
          IconButton(
            tooltip: 'Edit category icon',
            icon: Badge(
              backgroundColor: Theme.of(context).colorScheme.tertiary,
              alignment: Alignment.bottomRight,
              offset: const Offset(4, 4),
              label: Icon(
                Icons.edit_rounded,
                size: 11,
                color: Theme.of(context).colorScheme.onTertiary,
              ),
              child: badge(selected!),
            ),
            onPressed: () async {
              if (await editIcon(context, current) && context.mounted)
                await reload();
            },
          ),
      ],
    );
  }
}
