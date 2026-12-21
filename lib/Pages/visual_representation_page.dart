import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../Bloc/Settings/customization.dart';
import '../Bloc/savings_cubit.dart';
import '../Bloc/transactions/transaction_bloc.dart';
import '../Bloc/transactions/transaction_state.dart';
import '../Database/database_helper.dart';
import '../Database/graph_report.dart';
import '../Model/transaction_model.dart';
import '../Theme/app_type.dart';
import '../Theme/theme.dart';
import '../Widgets/Custom/custom_date_picker.dart';
import '../Widgets/Custom/custom_scroll_physics.dart';
import '../Widgets/Graphs/chart_panel.dart';
import '../Widgets/Graphs/graph_layout.dart';
import '../Widgets/Graphs/line_chart.dart';
import '../Widgets/Graphs/report_cards.dart';

class VisualRepresentationPage extends StatefulWidget {
  const VisualRepresentationPage({super.key, this.load});
  final Future<GraphReport> Function(DateFilter?)? load;
  @override
  State<VisualRepresentationPage> createState() => _GraphsState();
}

class _GraphsState extends State<VisualRepresentationPage>
    with SingleTickerProviderStateMixin {
  late final tabs = TabController(length: GraphTab.values.length, vsync: this);
  DateFilter? filter;
  Future<GraphReport>? report;
  Object? revision;

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ledger = context.watch<TransactionBloc>().state;
    final savings = context.watch<SavingsCubit?>()?.state;
    final current = (ledger, savings, filter);
    if (revision != current) {
      revision = current;
      final period = filter;
      report =
          widget.load?.call(period) ??
          ledgerDatabase.transaction((tx) => readGraphReport(tx, period));
    }
    final c = Theme.of(context).colorScheme;
    final layout = GraphLayout(
      context.watchSection(Section.charts)[Option.graphLayout] as String,
    );
    final names = ledger is TransactionLoaded
        ? ledger.categoryMap
        : const <String, String>{};
    final radius = BorderRadius.circular(context.panelRadius);
    final large =
        MediaQuery.textScalerOf(context).scale(14) > 17 ||
        MediaQuery.sizeOf(context).width < 350;
    return Scaffold(
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.surfaceContainer,
              borderRadius: radius,
            ),
            child: TabBar(
              controller: tabs,
              isScrollable: large,
              tabAlignment: large ? TabAlignment.start : TabAlignment.fill,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(color: c.tertiary, borderRadius: radius),
              dividerColor: Colors.transparent,
              labelColor: monochromeOn(c.tertiary),
              unselectedLabelColor: c.onSurface,
              labelPadding: EdgeInsets.symmetric(horizontal: large ? 12 : 4),
              labelStyle: AppType.tileSubtitle.copyWith(
                fontWeight: FontWeight.w700,
              ),
              tabs: [
                for (final t in GraphTab.values)
                  Tab(
                    height: 42,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(t.label),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 3, 12, 7),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: DateFilterButton(
                      filter: filter,
                      onChanged: (v) => setState(() => filter = v),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Arrange graphs',
                  icon: const Icon(Icons.tune_rounded),
                  onPressed: () =>
                      editGraphs(context, GraphTab.values[tabs.index]),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<GraphReport>(
              future: report,
              builder: (context, snapshot) {
                if (snapshot.hasError)
                  return Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry loading graphs'),
                      onPressed: () => setState(() => revision = null),
                    ),
                  );
                if (!snapshot.hasData || snapshot.data!.filter != filter)
                  return const Center(child: CircularProgressIndicator());
                return TabBarView(
                  controller: tabs,
                  children: [
                    for (final tab in GraphTab.values)
                      ChartsSection(
                        key: ValueKey((tab, filter)),
                        type: tab == GraphTab.income
                            ? Type.income
                            : Type.expense,
                        dateFilter: filter,
                        tab: tab,
                        report: snapshot.requireData,
                        charts: layout.visible(tab),
                        names: names,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ChartsSection extends StatelessWidget {
  const ChartsSection({
    super.key,
    required this.type,
    required this.dateFilter,
    this.tab = GraphTab.expenses,
    this.report,
    this.charts = const [GraphKind.share, GraphKind.amounts, GraphKind.trend],
    this.names = const {},
  });
  final Type type;
  final DateFilter? dateFilter;
  final GraphTab tab;
  final GraphReport? report;
  final List<GraphKind> charts;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final summary = report == null ? 0 : 1;
    final noData =
        report != null &&
        switch (tab) {
          GraphTab.expenses => report!.expenses.isEmpty,
          GraphTab.income => report!.income.isEmpty,
          GraphTab.savings =>
            report!.goals.isEmpty &&
                report!.savings.isEmpty &&
                report!.savedBefore == 0,
          GraphTab.overview =>
            report!.income.isEmpty &&
                report!.expenses.isEmpty &&
                report!.principal.isEmpty &&
                report!.adjustments.isEmpty &&
                report!.people.isEmpty &&
                report!.opening == 0,
        };
    return ListView.builder(
      physics: const BouncingScrollPhysicsModified(),
      key: PageStorageKey((tab, dateFilter)),
      padding: const EdgeInsets.only(bottom: 108),
      itemCount: summary + (charts.isEmpty || noData ? 1 : charts.length),
      itemBuilder: (context, index) {
        Widget item() {
          if (index < summary) return GraphSummary(tab: tab, data: report!);
          if (charts.isEmpty)
            return TextButton.icon(
              onPressed: () => editGraphs(context, tab),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('Show graphs'),
            );
          if (noData)
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No activity for this period.')),
            );
          final kind = charts[index - summary];
          return switch (kind) {
            GraphKind.share || GraphKind.amounts => ChartPanel(
              type: type,
              filter: dateFilter,
              bars: kind == GraphKind.amounts,
            ),
            GraphKind.trend => ExpenseLineChartCard(
              type: type,
              filter: dateFilter,
            ),
            _ => ReportCard(
              key: ValueKey(kind),
              data: report!,
              tab: tab,
              kind: kind,
              names: names,
            ),
          };
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: item(),
        );
      },
    );
  }
}
