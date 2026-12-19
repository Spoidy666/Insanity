import '../../Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import '../../Database/ledger_queries.dart';

import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Bloc/transactions/transaction__event.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_state.dart';
import 'package:spring_autumn/Database/database_helper.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import '../Cards/transaction_tile.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

enum TransactionFilter { all, income, expense }

class RecentTransactions extends StatelessWidget {
  final TransactionFilter filter;
  final DateFilter? dateFilter;

  const RecentTransactions({
    super.key,
    required this.filter,
    required this.dateFilter,
  });

  static final _monthFormat = DateFormat('MMMM yyyy', 'en_US');
  @override
  Widget build(BuildContext context) {
    final bloc = context.read<TransactionBloc>();
    final type = filter == TransactionFilter.all ? null : filter.name;
    final scope = scopeFor(type, dateFilter);
    return BlocBuilder<TransactionBloc, TransactionState>(
      buildWhen: (a, b) =>
          a is! TransactionLoaded ||
          b is! TransactionLoaded ||
          a.categoryMap != b.categoryMap ||
          a.refreshFailed != b.refreshFailed,
      builder: (context, state) {
        if (state is TransactionFailure) {
          return SliverToBoxAdapter(
            child: _Retry(onTap: () => bloc.add(const LoadTransactions())),
          );
        }
        if (state is! TransactionLoaded) return const _Skeleton();
        final feed = bloc.feed(scope);
        final currency = context.select<CurrencyCubit, AppCurrency>(
          (c) => c.state,
        );
        final list = ListenableBuilder(
          listenable: feed,
          builder: (context, _) {
            if (feed.length == 0) {
              if (feed.failed)
                return SliverToBoxAdapter(
                  child: _Retry(onTap: () => feed.load(retry: true)),
                );
              if (feed.more) return const _Skeleton();
              return const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No transactions yet')),
              );
            }
            final formatter = currency.moneyFormat(withSymbol: false);
            return SuperSliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                if (index >= feed.length) {
                  if (feed.failures.contains(feed.pageCount))
                    return _Retry(onTap: () => feed.load(retry: true));
                  if (feed.more) feed.load();
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (feed.more && index >= feed.length - 10) feed.load();
                final item = feed.at(index);
                final tx = item.row;
                if (tx == null) {
                  if (feed.failures.contains(item.page))
                    return _Retry(
                      onTap: () => feed.load(page: item.page, retry: true),
                    );
                  feed.load(page: item.page);
                  return const SizedBox(height: 76);
                }
                final date = DateTime.fromMillisecondsSinceEpoch(
                  tx['transaction_timestamp'] as int,
                );
                final prev = item.previousTime == null
                    ? null
                    : DateTime.fromMillisecondsSinceEpoch(item.previousTime!);
                final header =
                    prev == null ||
                    date.year != prev.year ||
                    date.month != prev.month;
                final month = scopeFor(
                  type,
                  DateFilter(date, DateFilterMode.month),
                );
                final totalScope = dateFilter?.mode == DateFilterMode.day
                    ? scope
                    : month;
                return Column(
                  key: ValueKey(tx['id']),
                  children: [
                    if (header)
                      _MonthHeader(
                        key: ValueKey(totalScope),
                        label: _monthFormat.format(date),
                        scope: totalScope,
                        currency: currency,
                      ),
                    TransactionSlidableTile(
                      tx: tx,
                      formatter: formatter,
                      categoryName:
                          state.categoryMap[tx['category_id']] ?? 'Unknown',
                    ),
                  ],
                );
              }, childCount: feed.length + (feed.more ? 1 : 0)),
            );
          },
        );
        if (!state.refreshFailed) return list;
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: _Retry(onTap: () => bloc.add(const LoadTransactions())),
            ),
            list,
          ],
        );
      },
    );
  }
}

class _MonthHeader extends StatefulWidget {
  const _MonthHeader({
    super.key,
    required this.label,
    required this.scope,
    required this.currency,
  });
  final String label;
  final Scope scope;
  final AppCurrency currency;
  @override
  State<_MonthHeader> createState() => _MonthHeaderState();
}

class _MonthHeaderState extends State<_MonthHeader> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          FutureBuilder<double>(
            future: context.read<TransactionBloc>().month(widget.scope),
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: () => setState(() {}),
                );
              final amount = snapshot.data;
              if (amount == null) return const Text('…');
              return Text(
                "${amount >= 0 ? '+' : ''}${widget.currency.moneyFormat().format(amount)}",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: amount >= 0 ? colors.income : colors.expense,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.refresh),
      label: const Text('Retry loading transactions'),
    ),
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();
  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Column(
      children: [
        for (int i = 0; i < 5; i++)
          Container(
            height: 70,
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: Theme.of(context).colorScheme.surfaceContainer,
            ),
          ),
      ],
    ),
  );
}

class TransactionSlidableTile extends StatefulWidget {
  final Map<String, Object?> tx;
  final String categoryName;
  final NumberFormat formatter;

  const TransactionSlidableTile({
    super.key,
    required this.tx,
    required this.categoryName,
    required this.formatter,
  });

  @override
  State<TransactionSlidableTile> createState() =>
      _TransactionSlidableTileState();
}

class _TransactionSlidableTileState extends State<TransactionSlidableTile>
    with SingleTickerProviderStateMixin {
  SlidableController? _controller;
  ValueNotifier<bool>? _scrolling;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    _scrolling?.removeListener(_resume);
    final position = Scrollable.maybeOf(context)?.position;
    if (position != null &&
        position.isScrollingNotifier.value &&
        Scrollable.recommendDeferredLoadingForContext(context)) {
      _scrolling = position.isScrollingNotifier..addListener(_resume);
    } else {
      _attach();
    }
  }

  void _resume() {
    if (_scrolling?.value == false && mounted) setState(_attach);
  }

  void _attach() {
    _scrolling?.removeListener(_resume);
    _scrolling = null;
    _controller = SlidableController(this)..animation.addListener(_handleSlide);
  }

  bool _popupShown = false;

  void _handleSlide() {
    if (_controller!.animation.value >= 0.4 && !_popupShown) {
      _popupShown = true;
      _showActionPopup(context, widget.tx);
      _controller!.close();
    }
  }

  @override
  void dispose() {
    _scrolling?.removeListener(_resume);
    _controller?.animation.removeListener(_handleSlide);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tile = TransactionTile(
      transaction: widget.tx,
      formatter: widget.formatter,
      categoryName: widget.categoryName,
    );
    if (_controller == null) return tile;
    return Slidable(
      key: ValueKey(widget.tx['id']),
      controller: _controller,
      endActionPane: ActionPane(
        motion: const StretchMotion(),
        extentRatio: 0.5,
        children: [
          Expanded(
            child: Container(
              color: Theme.of(context).colorScheme.surface,
              alignment: Alignment.center,
              child: Icon(Iconsax.trash, color: Colors.red),
            ),
          ),
        ],
      ),
      child: tile,
    );
  }

  void _showActionPopup(BuildContext context, Map<String, Object?> tx) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Delete Transaction?",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  "This action cannot be undone.",
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.secondary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          "Cancel",
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () async {
                          final bloc = context.read<TransactionBloc>();
                          await deleteTransaction(tx['id'] as String);
                          if (!bloc.isClosed) bloc.add(TransactionDeleted(tx));
                          if (context.mounted) Navigator.pop(context);
                        },
                        child: const Text(
                          "Delete",
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() {
      _popupShown = false;
    });
  }
}
