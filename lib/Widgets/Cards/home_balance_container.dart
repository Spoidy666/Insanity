import '../../Bloc/savings_cubit.dart';
import '../../Model/savings.dart';
import '../../Database/database_helper.dart' show openingTotal;
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_state.dart';
import 'package:spring_autumn/Widgets/Custom/custom_bold_text.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Database/ledger_queries.dart';
import '../../Theme/theme.dart';
import '../../Model/transaction_model.dart';

class HomeBalanceContainer extends StatefulWidget {
  const HomeBalanceContainer({super.key});
  @override
  State<HomeBalanceContainer> createState() => _HomeBalanceContainerState();
}

class _HomeBalanceContainerState extends State<HomeBalanceContainer> {
  bool expanded = false;
  late bool hidden = context.settings.enabled(Option.private);
  @override
  Widget build(BuildContext context) {
    final p = context.watchSection(Section.home);
    final radius = context.panelRadius;
    final c = Theme.of(context).colorScheme;
    final modern = p[Option.balance] == 'Modern';
    final canExpand = p[Option.breakdown] == 'Expandable';
    final visible = canExpand
        ? expanded
        : p[Option.breakdown] == 'Always visible';
    final formatter = context
        .select<CurrencyCubit, AppCurrency>((b) => b.state)
        .moneyFormat();
    final now = DateTime.now();
    final savings = context.watch<SavingsCubit?>();
    return FutureBuilder<Overview>(
      future: savings?.state,
      builder: (context, overview) {
        if (savings != null && !overview.hasData) {
          return overview.hasError
              ? TextButton(
                  onPressed: savings.refresh,
                  child: const Text('Retry balance'),
                )
              : const SizedBox(height: 110);
        }
        final reserved = (overview.data?.reserved ?? 0) / 100;
        final available = p[Option.funds] == 'Available';
        return BlocBuilder<TransactionBloc, TransactionState>(
          builder: (context, state) {
            if (state is! TransactionLoaded || state.refreshFailed)
              return const SizedBox.shrink();
            final total = overview.hasData
                ? overview.requireData.total / 100
                : openingTotal + state.cash + state.card + state.upi;
            final showMonthly = p.enabled(Option.monthly),
                showInsights = p.enabled(Option.insights);
            final summary = !hidden && (showMonthly || showInsights)
                ? context.read<TransactionBloc>().summary(
                    scopeFor(null, DateFilter(now, DateFilterMode.month)),
                  )
                : null;
            return FutureBuilder<MonthSummary>(
              future: summary,
              builder: (context, snapshot) {
                final data = snapshot.data;
                String money(double? value) => hidden
                    ? '••••'
                    : value == null
                    ? '—'
                    : formatter.format(value);
                Widget metric(String label, double? value, {Color? color}) =>
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: AppType.tileSubtitle.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            money(value),
                            style: AppType.tileTitle.copyWith(
                              color: color ?? c.onSurface,
                            ),
                          ),
                        ),
                      ],
                    );
                return Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      padding: EdgeInsets.symmetric(
                        horizontal: modern ? 16 : 4,
                        vertical: modern ? 7 : 0,
                      ),
                      decoration: modern
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(radius),
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainer,
                            )
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      InkWell(
                                        onTap: canExpand
                                            ? () => setState(
                                                () => expanded = !expanded,
                                              )
                                            : null,
                                        child: Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                available
                                                    ? reserved == 0
                                                          ? 'Remaining Balance'
                                                          : 'Available balance'
                                                    : 'Total balance',
                                                style: AppType.tileTitle,
                                              ),
                                            ),
                                            if (canExpand)
                                              AnimatedRotation(
                                                turns: expanded ? .5 : 0,
                                                duration: Motion.page(context),
                                                child: const Icon(
                                                  Icons.keyboard_arrow_down,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onDoubleTap: () =>
                                            setState(() => hidden = !hidden),
                                        onTap: canExpand
                                            ? () => setState(
                                                () => expanded = !expanded,
                                              )
                                            : null,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: hidden
                                              ? const Text(
                                                  '••••',
                                                  style: TextStyle(
                                                    fontSize: AppType.balance,
                                                  ),
                                                )
                                              : _amount(
                                                  available
                                                      ? total - reserved
                                                      : total,
                                                  formatter,
                                                  AppType.balance,
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: hidden
                                    ? 'Show balance'
                                    : 'Hide balance',
                                onPressed: () =>
                                    setState(() => hidden = !hidden),
                                icon: Icon(
                                  hidden
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: c.onSurface,
                                ),
                              ),
                            ],
                          ),
                          if (!hidden &&
                              reserved > 0 &&
                              p.enabled(Option.allocation))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: metric('In savings', reserved),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: metric(
                                      available
                                          ? 'Total balance'
                                          : 'Available balance',
                                      available ? total : total - reserved,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          AnimatedSize(
                            duration: Motion.page(context),
                            alignment: Alignment.topCenter,
                            curve: Motion.ease,
                            child: visible && !hidden
                                ? Column(
                                    children: [
                                      if (p[Option.breakdownSource] ==
                                              'Account' &&
                                          overview.hasData) ...[
                                        for (final a
                                            in overview.requireData.accounts)
                                          if (!a.archived)
                                            _methodRow(
                                              a.name,
                                              (available
                                                      ? a.available
                                                      : a.balance) /
                                                  100,
                                              formatter,
                                            ),
                                      ] else ...[
                                        if (openingTotal != 0)
                                          _methodRow(
                                            'Opening balances',
                                            openingTotal,
                                            formatter,
                                          ),
                                        _methodRow(
                                          'Cash',
                                          state.cash,
                                          formatter,
                                        ),
                                        _methodRow(
                                          'Card',
                                          state.card,
                                          formatter,
                                        ),
                                        _methodRow('UPI', state.upi, formatter),
                                      ],
                                    ],
                                  )
                                : const SizedBox.shrink(),
                          ),
                          if (showMonthly) ...[
                            SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: metric(
                                    'Income · ${DateFormat.MMM().format(now)}',
                                    data?.income,
                                    color: c.income,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: metric(
                                    'Expenses · ${DateFormat.MMM().format(now)}',
                                    data?.expense,
                                    color: c.expense,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (showInsights)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Row(
                          children: [
                            for (final item in <(String, double?)>[
                              (
                                'Monthly net',
                                data == null
                                    ? null
                                    : data.income - data.expense,
                              ),
                              (
                                'Daily average',
                                data == null ? null : data.expense / now.day,
                              ),
                              ('Largest expense', data?.largest),
                            ])
                              Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 134,
                                  maxWidth: 204,
                                ),
                                decoration: BoxDecoration(
                                  color: c.surfaceContainer,
                                  borderRadius: BorderRadius.circular(radius),
                                ),
                                child: metric(item.$1, item.$2),
                              ),
                          ],
                        ),
                      ),
                    if (snapshot.hasError &&
                        !hidden &&
                        (showMonthly || showInsights))
                      IconButton(
                        tooltip: 'Retry monthly summary',
                        onPressed: () => setState(() {}),
                        icon: const Icon(Icons.refresh),
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _amount(double amount, NumberFormat formatter, double size) {
    return Semantics(
      label: formatter.format(amount),
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(formatter),
          tween: Tween(end: amount),
          duration: Motion.chart(context),
          curve: Motion.ease,
          builder: (context, value, _) =>
              CustomBoldText(text: formatter.format(value), size: size),
        ),
      ),
    );
  }

  Widget _methodRow(String label, double amount, NumberFormat formatter) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _amount(amount, formatter, AppType.body),
            ),
          ),
        ],
      ),
    );
  }
}
