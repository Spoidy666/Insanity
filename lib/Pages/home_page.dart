import '../Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:spring_autumn/Widgets/Custom/custom_date_picker.dart';
import '../Widgets/Transaction/ledger_filter_button.dart';
import '../Database/ledger_queries.dart';
import 'package:flutter/material.dart';
import '../Widgets/Transaction/smart_period.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Widgets/Custom/custom_bold_text.dart';
import 'package:spring_autumn/Widgets/Cards/home_balance_container.dart';
import 'package:spring_autumn/Widgets/Transaction/recent_transactions.dart';
import 'package:spring_autumn/Widgets/Custom/custom_scroll_physics.dart';

final ValueNotifier<DateFilter?> selectedFilterNotifier = SmartFilter();

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.query});
  final String? query;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with AutomaticKeepAliveClientMixin {
  LedgerFilter advanced = const LedgerFilter();
  TransactionFilter filter = TransactionFilter.all;
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final prefs = context.watchSection(Section.home);
    final active = prefs.enabled(Option.filters)
        ? filter
        : TransactionFilter.all;
    final hasSearch = prefs.enabled(Option.search) && widget.query != null;
    final term = hasSearch ? widget.query! : '';
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      body: PeriodBuilder(
        valueListenable: selectedFilterNotifier,
        builder: (context, dateFilter, _) {
          return CustomScrollView(
            key: PageStorageKey(('home', hasSearch, advanced)),
            physics: const BouncingScrollPhysicsModified(),
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    if (!hasSearch) const HomeBalanceContainer(),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: CustomBoldText(
                                text: "Transactions",
                                size: AppType.title,
                              ),
                            ),
                          ),

                          Flexible(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: DateFilterButton(
                                filter: dateFilter,
                                onChanged: (filter) =>
                                    selectedFilterNotifier.value = filter,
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
                    if (prefs.enabled(Option.filters))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              for (final type in TransactionFilter.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(
                                      type == TransactionFilter.expense
                                          ? 'Expenses'
                                          : type.displayName,
                                    ),
                                    selected: type == active,
                                    showCheckmark: false,
                                    selectedColor: c.tertiary,
                                    backgroundColor: c.surfaceContainer,
                                    labelStyle: AppType.tileSubtitle.copyWith(
                                      color: type == active
                                          ? c.onTertiary
                                          : c.onSurface,
                                    ),
                                    side: BorderSide.none,
                                    onSelected: (_) =>
                                        setState(() => filter = type),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              RecentTransactions(
                key: ValueKey((active, term)),
                search: term,
                advanced: advanced,
                filter: active,
                dateFilter: dateFilter,
              ),
            ],
          );
        },
      ),
    );
  }
}
