import 'graph_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Bloc/currency/currency_cubit.dart';
import '../../Bloc/transactions/transaction_bloc.dart';
import '../../Bloc/transactions/transaction_state.dart';
import '../../Database/ledger_queries.dart';
import '../../Model/transaction_model.dart';
import '../../Theme/app_type.dart';
import '../../Theme/motion.dart';
import '../Custom/category_badge.dart';
import '../Custom/custom_button_one.dart';
import '../Transaction/recent_transactions.dart';
import 'bar_graph.dart';
import 'chart_data.dart';
import 'chart_model.dart';
import 'pie_chart.dart';
import 'line_chart.dart';

void expandChart(BuildContext context, String title, Widget chart) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: Motion.page(context),
      reverseTransitionDuration: Motion.page(context),
      pageBuilder: (_, __, ___) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: Center(child: SingleChildScrollView(child: chart)),
        ),
      ),
      transitionsBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Motion.ease)),
        child: child,
      ),
    ),
  );
}

class ChartPanel extends StatelessWidget {
  const ChartPanel({
    super.key,
    required this.type,
    required this.filter,
    this.advanced = const LedgerFilter(),
    this.bars,
    this.full = false,
  });
  static const _pageHeight = 224.0 + kMinInteractiveDimension;
  static const _dotsHeight = 32.0;
  static const _insets = EdgeInsets.fromLTRB(14, 4, 14, 6);
  final Type type;
  final DateFilter? filter;
  final LedgerFilter advanced;
  // The ledger uses a pager. Graphs pins one plot per panel.
  final bool? bars;
  final bool full;
  @override
  Widget build(BuildContext context) {
    final scope = scopeFor(type.name, filter, advanced: advanced);
    final options = context.watchSection(Section.charts);
    final theme = Theme.of(context);
    final label = type == Type.income ? 'Income' : 'Expenses';
    final title = bars == true ? 'By amount' : 'Category share';
    final height = full
        ? (MediaQuery.sizeOf(context).height - 186).clamp(210.0, 740.0)
        : 236.0;
    final contentHeight = bars == null
        ? _pageHeight + _dotsHeight
        : height + (full ? 0 : kMinInteractiveDimension) + 40;
    return ChartData<Map<String, double>>(
      key: ValueKey(type),
      loadingHeight: contentHeight + _insets.vertical,
      load: (bloc) => bloc.categories(scope),
      builder: (context, totals, names) {
        final data = ChartModel(totals, names, options, theme.brightness);
        if (data.slices.isEmpty) {
          return bars == true || bars == null
              ? const SizedBox.shrink()
              : const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('No transactions for this period')),
                );
        }
        final format = context.watch<CurrencyCubit>().state.moneyFormat();
        Widget plot(bool bar) => bar
            ? CategoryBars(data: data, format: format, label: label)
            : CategoryDonut(data: data, format: format, label: label);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: _insets,
          decoration: BoxDecoration(
            color: bars == null
                ? theme.colorScheme.surfaceContainerLow
                : theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(context.panelRadius),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (bars != null && !full)
                Row(
                  children: [
                    Expanded(child: Text(title, style: AppType.heading)),
                    IconButton(
                      tooltip: 'Expand $title',
                      onPressed: () => expandChart(
                        context,
                        label,
                        ChartPanel(
                          type: type,
                          filter: filter,
                          advanced: advanced,
                          bars: bars,
                          full: true,
                        ),
                      ),
                      icon: const Icon(Icons.fullscreen_rounded),
                    ),
                  ],
                ),
              if (bars == null)
                _Carousel(
                  key: PageStorageKey((type, options[Option.defaultChart])),
                  model: data,
                  plot: (i) => i == 2
                      ? ExpenseLineChartCard(
                          type: type,
                          filter: filter,
                          advanced: advanced,
                          embedded: true,
                        )
                      : plot(i == 1),
                  breakdown: () => _breakdown(context, type, filter, advanced),
                )
              else
                SizedBox(height: height, child: plot(bars!)),
              if (bars != null)
                CustomButtonOne(
                  text: 'View breakdown',
                  type: ButtonType.inline,
                  icon: Icons.sort_rounded,
                  foreground: theme.colorScheme.onSurface,
                  onTap: () => _breakdown(context, type, filter, advanced),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Carousel extends StatefulWidget {
  const _Carousel({
    super.key,
    required this.model,
    required this.plot,
    required this.breakdown,
  });
  final ChartModel model;
  final Widget Function(int) plot;
  final VoidCallback breakdown;
  @override
  State<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<_Carousel> {
  late int index = switch (widget.model.settings[Option.defaultChart]) {
    'Line' => 2,
    'Bars' => 1,
    _ => 0,
  };
  late final controller = PageController(initialPage: index);
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final duration = widget.model.duration(context);
    return Column(
      children: [
        SizedBox(
          height: ChartPanel._pageHeight,
          child: PageView.builder(
            controller: controller,
            itemCount: 3,
            onPageChanged: (i) => setState(() => index = i),
            itemBuilder: (_, i) => i == 2
                ? widget.plot(i)
                : Column(
                    children: [
                      Expanded(child: widget.plot(i)),
                      CustomButtonOne(
                        text: 'View breakdown',
                        type: ButtonType.inline,
                        icon: Icons.sort_rounded,
                        foreground: ink,
                        onTap: widget.breakdown,
                      ),
                    ],
                  ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < 3; i++)
              Semantics(
                button: true,
                selected: i == index,
                label: const ['Donut chart', 'Bar chart', 'Line chart'][i],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (duration == Duration.zero) {
                      controller.jumpToPage(i);
                    } else {
                      controller.animateToPage(
                        i,
                        duration: duration,
                        curve: Motion.ease,
                      );
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: (ChartPanel._dotsHeight - 6) / 2,
                    ),
                    child: AnimatedContainer(
                      duration: duration,
                      height: 6,
                      width: i == index ? 18 : 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: ink.withValues(alpha: i == index ? .82 : .2),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

Future<void> _breakdown(
  BuildContext context,
  Type type,
  DateFilter? filter,
  LedgerFilter advanced,
) async {
  final scope = scopeFor(type.name, filter, advanced: advanced);
  final choice = await graphSheet<Slice>(
    context,
    title: type == Type.income ? 'Income by category' : 'Expenses by category',
    detail: 'Select a category to view its transactions',
    icon: Icons.pie_chart_outline,
    child: ChartData<Map<String, double>>(
      load: (b) => b.categories(scope),
      builder: (context, totals, names) {
        final model = ChartModel(
          totals,
          names,
          context.watchSection(Section.charts),
          Theme.of(context).brightness,
        );
        final current = context.watch<TransactionBloc>().state;
        final icons = current is TransactionLoaded
            ? current.categoryIcons
            : const <String, String>{};
        final format = context.watch<CurrencyCubit>().state.moneyFormat();
        return ListView.builder(
          itemCount: model.slices.length,
          itemBuilder: (_, i) {
            final item = model.slices[i];
            return GraphRow(
              child: ListTile(
                leading: CategoryBadge(
                  name: item.name,
                  iconKey: icons[item.id],
                  options: context.settings,
                  size: 38,
                ),
                title: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Text(item.name),
                    Text(format.format(item.value), style: AppType.tileTitle),
                  ],
                ),
                subtitle: Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: item.value / model.total,
                        color: item.color,
                        backgroundColor: item.color.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(model.share(item)),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(context, item),
              ),
            );
          },
        );
      },
    ),
  );
  if (choice == null || !context.mounted) return;
  await showChartTransactions(
    context,
    type,
    filter,
    choice.name,
    categoryId: choice.id,
    advanced: advanced,
  );
}

Future<void> showChartTransactions(
  BuildContext context,
  Type type,
  DateFilter? filter,
  String title, {
  LedgerFilter advanced = const LedgerFilter(),
  String? categoryId,
  int? hour,
}) async {
  await graphSheet<void>(
    context,
    title: title,
    icon: Icons.receipt_long_outlined,
    detail: type == Type.income
        ? 'Income transactions'
        : 'Expense transactions',
    child: CustomScrollView(
      slivers: [
        RecentTransactions(
          filter: type == Type.income
              ? TransactionFilter.income
              : TransactionFilter.expense,
          dateFilter: filter,
          categoryId: categoryId,
          advanced: advanced,
          hour: hour,
        ),
      ],
    ),
  );
}
