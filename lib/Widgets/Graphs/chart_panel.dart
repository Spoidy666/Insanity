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
    this.bars,
    this.full = false,
  });
  static const _plotHeight = 224.0;
  static const _dotsHeight = 32.0;
  static const _insets = EdgeInsets.fromLTRB(14, 4, 14, 6);
  final Type type;
  final DateFilter? filter;
  // The ledger uses a pager. Graphs pins one plot per panel.
  final bool? bars;
  final bool full;
  @override
  Widget build(BuildContext context) {
    final scope = scopeFor(type.name, filter);
    final options = context.watchSection(Section.charts);
    final theme = Theme.of(context);
    final label = type == Type.income ? 'Income' : 'Expenses';
    final title = bars == true ? 'By amount' : 'Category share';
    final height = full
        ? (MediaQuery.sizeOf(context).height - 186).clamp(210.0, 740.0)
        : 236.0;
    final contentHeight = bars == null
        ? _plotHeight + _dotsHeight
        : height + (full ? 0 : kMinInteractiveDimension);
    return ChartData<Map<String, double>>(
      key: ValueKey(type),
      loadingHeight: contentHeight + _insets.vertical + 40,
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
            color: theme.colorScheme.surfaceContainerLow,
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
                  plot: plot,
                )
              else
                SizedBox(height: height, child: plot(bars!)),
              CustomButtonOne(
                text: 'View breakdown',
                type: ButtonType.inline,
                icon: Icons.sort_rounded,
                foreground: theme.colorScheme.onSurface,
                onTap: () => _breakdown(context, type, filter),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Carousel extends StatefulWidget {
  const _Carousel({super.key, required this.model, required this.plot});
  final ChartModel model;
  final Widget Function(bool) plot;
  @override
  State<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<_Carousel> {
  late int index = widget.model.settings[Option.defaultChart] == 'Bars' ? 1 : 0;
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
          height: ChartPanel._plotHeight,
          child: PageView.builder(
            controller: controller,
            itemCount: 2,
            onPageChanged: (i) => setState(() => index = i),
            itemBuilder: (_, i) => widget.plot(i == 1),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < 2; i++)
              Semantics(
                button: true,
                selected: i == index,
                label: i == 0 ? 'Donut chart' : 'Bar chart',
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
) async {
  final scope = scopeFor(type.name, filter);
  final radius = BorderRadius.vertical(
    top: Radius.circular(context.settings.number(Option.corners)),
  );
  final choice = await showModalBottomSheet<Slice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: RoundedRectangleBorder(borderRadius: radius),
    sheetAnimationStyle: Motion.sheet(context),
    builder: (context) => FractionallySizedBox(
      heightFactor: .7,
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
          return Column(
            children: [
              Text(
                type == Type.income
                    ? 'Income by category'
                    : 'Expenses by category',
                style: AppType.pageTitle,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: model.slices.length,
                  itemBuilder: (_, i) {
                    final item = model.slices[i];
                    return ListTile(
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
                          Text(
                            format.format(item.value),
                            style: AppType.tileTitle,
                          ),
                        ],
                      ),
                      subtitle: Row(
                        children: [
                          Expanded(
                            child: LinearProgressIndicator(
                              value: item.value / model.total,
                              color: item.color,
                              backgroundColor: item.color.withValues(
                                alpha: .12,
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(model.share(item)),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pop(context, item),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  await showChartTransactions(
    context,
    type,
    filter,
    choice.name,
    categoryId: choice.id,
  );
}

Future<void> showChartTransactions(
  BuildContext context,
  Type type,
  DateFilter? filter,
  String title, {
  String? categoryId,
  int? hour,
}) async {
  final radius = BorderRadius.vertical(
    top: Radius.circular(context.settings.number(Option.corners)),
  );
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: RoundedRectangleBorder(borderRadius: radius),
    sheetAnimationStyle: Motion.sheet(context),
    builder: (_) => FractionallySizedBox(
      heightFactor: .78,
      child: Column(
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.pageTitle,
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                RecentTransactions(
                  filter: type == Type.income
                      ? TransactionFilter.income
                      : TransactionFilter.expense,
                  dateFilter: filter,
                  categoryId: categoryId,
                  hour: hour,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
