import '../Widgets/Transaction/ledger_filter_button.dart';
import '../Database/ledger_queries.dart';
import 'package:flutter/material.dart';
import '../Widgets/Transaction/smart_period.dart';
import '../Bloc/Settings/customization.dart';
import '../Model/transaction_model.dart';
import '../Theme/app_type.dart';
import '../Theme/theme.dart';
import '../Widgets/Custom/custom_date_picker.dart';
import '../Widgets/Custom/custom_scroll_physics.dart';
import '../Widgets/Graphs/chart_panel.dart';
import '../Widgets/Transaction/recent_transactions.dart';

class LedgerPage extends StatefulWidget {
  const LedgerPage({
    super.key,
    required this.type,
    required this.period,
    required this.query,
  });
  final Type type;
  final String? query;
  final ValueNotifier<DateFilter?> period;
  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<LedgerPage> {
  LedgerFilter advanced = const LedgerFilter();
  @override
  Widget build(BuildContext context) {
    final type = widget.type, period = widget.period, query = widget.query;
    final income = type == Type.income;
    final charts = context
        .watchSection(Section.charts)
        .enabled(Option.showCharts);
    final colors = Theme.of(context).colorScheme;
    final ink = income ? colors.tileGain : colors.tileDebt;
    return Scaffold(
      body: PeriodBuilder(
        type: type,
        valueListenable: period,
        builder: (context, date, _) {
          return CustomScrollView(
            key: PageStorageKey((type, query != null, advanced)),
            physics: const BouncingScrollPhysicsModified(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: ink.withValues(alpha: .11),
                        child: Icon(
                          income
                              ? Icons.south_west_rounded
                              : Icons.north_east_rounded,
                          color: ink,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            income ? 'Income' : 'Spending',
                            style: AppType.heading,
                          ),
                        ),
                      ),
                      Flexible(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: DateFilterButton(
                            filter: date,
                            onChanged: (value) => period.value = value,
                          ),
                        ),
                      ),
                      LedgerFilterButton(
                        value: advanced,
                        onChanged: (v) => setState(() => advanced = v),
                      ),
                    ],
                  ),
                ),
              ),
              if (query == null && charts)
                SliverToBoxAdapter(
                  child: ChartPanel(
                    type: type,
                    filter: date,
                    advanced: advanced,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 10)),
              RecentTransactions(
                filter: income
                    ? TransactionFilter.income
                    : TransactionFilter.expense,
                dateFilter: date,
                advanced: advanced,
                search: query ?? '',
              ),
            ],
          );
        },
      ),
    );
  }
}
