import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Theme/app_type.dart';
import 'graph_sheet.dart';
import '../Custom/custom_button_one.dart';

enum GraphKind {
  comparison('Income vs expenses'),
  flow('Net cash flow'),
  balance('Balance over time'),
  worth('Net worth'),
  debt('Net principal outstanding'),
  people('Principal by person'),
  interest('Loan interest'),
  share('Category share'),
  amounts('By amount'),
  trend('Trend'),
  accounts('By account'),
  calendar('Spending calendar'),
  methods('Payment methods'),
  categories('Category trends'),
  recurring('Recurring vs other'),
  growth('Savings growth'),
  goals('Goal progress');

  const GraphKind(this.title);
  final String title;
}

enum GraphTab {
  overview('Overview', [
    GraphKind.comparison,
    GraphKind.flow,
    GraphKind.balance,
    GraphKind.worth,
    GraphKind.debt,
    GraphKind.people,
    GraphKind.interest,
  ]),
  income('Income', [
    GraphKind.share,
    GraphKind.amounts,
    GraphKind.trend,
    GraphKind.accounts,
  ]),
  expenses('Expenses', [
    GraphKind.share,
    GraphKind.amounts,
    GraphKind.trend,
    GraphKind.calendar,
    GraphKind.methods,
    GraphKind.accounts,
    GraphKind.categories,
    GraphKind.recurring,
  ]),
  savings('Savings', [GraphKind.growth, GraphKind.goals]);

  const GraphTab(this.label, this.defaults);
  final String label;
  final List<GraphKind> defaults;
}

class GraphLayout {
  GraphLayout(String raw) {
    if (raw.isEmpty) return;
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return;
      for (final tab in GraphTab.values) {
        final list = data[tab.name];
        if (list is! List) continue;
        final ordered = <GraphKind>[];
        for (final kind in list.whereType<String>()) {
          final match = tab.defaults
              .where((k) => kind == k.name || kind == '-${k.name}')
              .firstOrNull;
          if (match == null || ordered.contains(match)) continue;
          ordered.add(match);
          if (kind.startsWith('-')) hidden.add((tab, match));
        }
        order[tab] = [
          ...ordered,
          ...tab.defaults.where((k) => !ordered.contains(k)),
        ];
      }
    } on FormatException {
      return;
    }
  }
  final order = {
    for (final t in GraphTab.values) t: [...t.defaults],
  };
  final hidden = <(GraphTab, GraphKind)>{};
  List<GraphKind> visible(GraphTab tab) =>
      order[tab]!.where((k) => !hidden.contains((tab, k))).toList();
  String encode() => jsonEncode({
    for (final t in GraphTab.values)
      t.name: [
        for (final k in order[t]!)
          hidden.contains((t, k)) ? '-${k.name}' : k.name,
      ],
  });
}

Future<void> editGraphs(
  BuildContext context, [
  GraphTab initial = GraphTab.overview,
]) async {
  final cubit = context.read<CustomizationCubit>();
  final layout = GraphLayout(cubit.state[Option.graphLayout] as String);
  var tab = initial;
  await graphSheet<void>(
    context,
    title: 'Arrange graphs',
    icon: Icons.tune_rounded,
    height: .84,
    detail: 'Drag the handle to reorder. Tap a graph to show or hide it.',
    child: StatefulBuilder(
      builder: (c, set) {
        final items = layout.order[tab]!, colors = Theme.of(c).colorScheme;
        void save(VoidCallback action) {
          set(action);
          cubit.update(Option.graphLayout, layout.encode());
        }

        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  for (final t in GraphTab.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: ChoiceChip(
                        showCheckmark: false,
                        selected: t == tab,
                        label: Text(t.label),
                        onSelected: (_) => set(() => tab = t),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${layout.visible(tab).length} of ${items.length} visible',
                      style: AppType.tileSubtitle,
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: Text('Reset ${tab.label}'),
                    onPressed: () => save(() {
                      layout.order[tab] = [...tab.defaults];
                      layout.hidden.removeWhere((e) => e.$1 == tab);
                    }),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                key: ValueKey(tab),
                buildDefaultDragHandles: false,
                itemCount: items.length,
                proxyDecorator: (child, index, animation) => ScaleTransition(
                  scale: Tween(begin: 1.0, end: 1.025).animate(animation),
                  child: child,
                ),
                onReorderItem: (from, to) =>
                    save(() => items.insert(to, items.removeAt(from))),
                itemBuilder: (context, i) {
                  final item = items[i],
                      key = (tab, item),
                      visible = !layout.hidden.contains(key);
                  final icon = switch (item) {
                    GraphKind.share => Icons.pie_chart_outline,
                    GraphKind.calendar => Icons.calendar_today_outlined,
                    GraphKind.accounts => Icons.account_balance_outlined,
                    GraphKind.people => Icons.people_outline,
                    GraphKind.recurring => Icons.repeat_rounded,
                    GraphKind.methods => Icons.payments_outlined,
                    GraphKind.goals => Icons.flag_outlined,
                    GraphKind.comparison ||
                    GraphKind.amounts ||
                    GraphKind.flow => Icons.bar_chart_rounded,
                    _ => Icons.show_chart_rounded,
                  };
                  return GraphRow(
                    key: ValueKey(item),
                    child: ListTile(
                      contentPadding: const EdgeInsets.only(left: 12, right: 2),
                      leading: CircleAvatar(
                        radius: 17,
                        backgroundColor: colors.tertiary.withValues(
                          alpha: visible ? 0.12 : 0.04,
                        ),
                        child: Icon(
                          icon,
                          size: 19,
                          color: visible
                              ? colors.tertiary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      title: Text(
                        item.title,
                        style: AppType.tileTitle.copyWith(
                          color: visible
                              ? colors.onSurface
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      onTap: () => save(() {
                        if (visible) {
                          layout.hidden.add(key);
                        } else {
                          layout.hidden.remove(key);
                        }
                      }),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            visible
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            semanticLabel: visible ? 'Visible' : 'Hidden',
                            size: 20,
                            color: visible
                                ? colors.tertiary
                                : colors.onSurfaceVariant,
                          ),
                          ReorderableDragStartListener(
                            index: i,
                            child: const SizedBox(
                              width: 44,
                              height: 48,
                              child: Icon(Icons.drag_indicator_rounded),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: SizedBox(
                width: double.infinity,
                child: CustomButtonOne(
                  text: 'Done',
                  onTap: () => Navigator.pop(c),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
