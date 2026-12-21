import '../../Bloc/Settings/customization.dart';
import 'edit_transaction_sheet.dart';
import 'transaction_details_dialog.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:flutter/physics.dart' show SpringSimulation;
import '../../Bloc/transactions/transaction_feed.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:spring_autumn/Theme/motion.dart';
import '../../Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import '../../Database/ledger_queries.dart';

import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_event.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_state.dart';
import 'package:spring_autumn/Database/database_helper.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import '../Cards/transaction_tile.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

enum TransactionFilter { all, income, expense }

class RecentTransactions extends StatefulWidget {
  final LedgerFilter advanced;
  final int? hour;
  final String? categoryId;
  final String search;
  final TransactionFilter filter;
  final DateFilter? dateFilter;

  const RecentTransactions({
    super.key,
    required this.filter,
    required this.dateFilter,
    this.advanced = const LedgerFilter(),
    this.categoryId,
    this.hour,
    this.search = "",
  });

  @override
  State<RecentTransactions> createState() => _RecentTransactionsState();
}

class _RecentTransactionsState extends State<RecentTransactions>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fold;
  @override
  void initState() {
    super.initState();
    _fold = AnimationController(vsync: this);
  }

  Scope? _moving;
  int _limit = 0;

  @override
  void dispose() {
    _fold.dispose();
    super.dispose();
  }

  final collapsed = <Scope>{};
  final selected = <String>{};
  @override
  void didUpdateWidget(RecentTransactions old) {
    super.didUpdateWidget(old);
    if (old.dateFilter != widget.dateFilter ||
        old.filter != widget.filter ||
        old.hour != widget.hour ||
        old.categoryId != widget.categoryId ||
        old.advanced != widget.advanced ||
        old.search != widget.search) {
      _fold.stop();
      _moving = null;
      collapsed.clear();
      selected.clear();
    }
  }

  void toggle(Scope key, int index, double tileHeight) {
    final duration = Motion.select(context);
    final opening = collapsed.contains(key);
    if (_moving != key) _fold.value = opening ? 0 : 1;
    setState(() {
      if (opening) {
        collapsed.remove(key);
      } else {
        collapsed.add(key);
      }
      _moving = duration == Duration.zero ? null : key;
      // Only animate a viewport of rows, even for months with thousands of entries.
      _limit =
          index + (MediaQuery.sizeOf(context).height / tileHeight).ceil() + 1;
    });
    if (_moving == null) {
      _fold.stop();
      return;
    }
    _fold
        .animateTo(opening ? 1 : 0, duration: duration, curve: Motion.ease)
        .then((_) {
          if (mounted && _moving == key) setState(() => _moving = null);
        });
  }

  Widget _reveal(Widget child) => SizeTransition(
    sizeFactor: _fold,
    alignment: Alignment.topCenter,
    child: IgnorePointer(
      child: FadeTransition(opacity: _fold, child: child),
    ),
  );

  Future<void> removeSelected() async {
    final ids = selected.toList();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${ids.length} selected?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          CustomButtonOne(
            text: 'Cancel',
            type: ButtonType.secondary,
            onTap: () => Navigator.pop(ctx, false),
          ),
          CustomButtonOne(
            text: 'Delete',
            type: ButtonType.danger,
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final bloc = context.read<TransactionBloc>();
    try {
      await deleteSelectedTransactions(ids);
      if (!bloc.isClosed) bloc.add(const LoadTransactions());
      if (mounted) setState(selected.clear);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete transactions')),
        );
    }
  }

  static final _dayFormat = DateFormat('EEE, d MMM yyyy');
  String dayName(DateTime date, bool relative) {
    final now = DateTime.now();
    if (relative && DateUtils.isSameDay(date, now)) return 'Today';
    if (relative &&
        DateUtils.isSameDay(date, DateTime(now.year, now.month, now.day - 1)))
      return 'Yesterday';
    return _dayFormat.format(date);
  }

  static final _monthFormat = DateFormat('MMMM yyyy', 'en_US');
  @override
  Widget build(BuildContext context) {
    final bloc = context.read<TransactionBloc>();
    final filter = widget.filter;
    final dateFilter = widget.dateFilter;
    final p = context.watchSection(Section.groups);
    final tiles = context.watchSection(Section.tiles);
    final gestures = context.watchSection(Section.gestures);
    final byDay = p[Option.grouping] == 'Day';
    final grouped = p[Option.grouping] != 'None';
    final canCollapse = p.enabled(Option.collapse) && grouped;
    final type = filter == TransactionFilter.all ? null : filter.name;

    return BlocBuilder<TransactionBloc, TransactionState>(
      buildWhen: (a, b) =>
          widget.search.isNotEmpty ||
          a is! TransactionLoaded ||
          b is! TransactionLoaded ||
          a.categoryMap != b.categoryMap ||
          a.categoryIcons != b.categoryIcons ||
          a.refreshFailed != b.refreshFailed,
      builder: (context, state) {
        if (state is TransactionFailure) {
          return SliverToBoxAdapter(
            child: _Retry(onTap: () => bloc.add(const LoadTransactions())),
          );
        }
        if (state is! TransactionLoaded) return _Skeleton(tiles);
        final term = widget.search.toLowerCase();
        final ids = widget.categoryId != null
            ? [widget.categoryId!]
            : term.isEmpty
            ? <String>[]
            : [
                for (final e in state.categoryMap.entries)
                  if (e.value.toLowerCase().contains(term)) e.key,
              ];
        final match = ids.isEmpty ? null : CategoryMatch(ids);
        final scope = scopeFor(
          type,
          dateFilter,
          search: widget.search,
          categories: match,
          advanced: widget.advanced,
          hour: widget.hour,
        );
        final feed = bloc.feed(scope);
        final currency = context.select<CurrencyCubit, AppCurrency>(
          (c) => c.state,
        );
        final list = _FeedView(
          key: ValueKey((
            scope.type,
            scope.search,
            scope.categories,
            scope.advanced,
            scope.hour,
          )),
          feed: feed,
          builder: (context, change, progress) {
            final removed =
                (!canCollapse || (collapsed.isEmpty && _moving == null)) &&
                    change?.after == null
                ? change?.removedIndex
                : null;
            if (feed.length == 0 && removed == null) {
              if (feed.failed)
                return SliverToBoxAdapter(
                  child: _Retry(onTap: () => feed.load(retry: true)),
                );
              if (feed.more) return _Skeleton(tiles);
              return SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    widget.search.isNotEmpty ||
                            widget.advanced.count > 0 ||
                            dateFilter != null ||
                            type != null
                        ? 'No matching transactions'
                        : 'No transactions yet',
                  ),
                ),
              );
            }
            final formatter = currency.moneyFormat();
            final showMonth =
                grouped &&
                (!byDay ||
                    (p.enabled(Option.monthlyNet) &&
                        dateFilter?.mode != DateFilterMode.day));

            // Keep one header slot per closed group. Nested closed days
            // are covered by their parent month while it is folded.
            // A folding group can expose the end sentinel for just one frame.
            final deferPaging =
                canCollapse && (_moving != null || collapsed.isNotEmpty);
            final gaps = <(int, int)>[];
            int hidden = 0;
            if (deferPaging) {
              final groups =
                  {...collapsed, if (_moving != null) _moving!}.where((g) {
                    final start = DateTime.fromMillisecondsSinceEpoch(g.start!);
                    final daily =
                        DateTime(
                          start.year,
                          start.month,
                          start.day + 1,
                        ).millisecondsSinceEpoch ==
                        g.end;
                    return daily ? byDay : showMonth;
                  }).toList()..sort(
                    (a, b) => b.end!.compareTo(a.end!) != 0
                        ? b.end!.compareTo(a.end!)
                        : a.start!.compareTo(b.start!),
                  );
              for (final group in groups) {
                final first = feed.firstBefore(group.end!);
                final end = feed.firstBefore(group.start!);
                final keep = group == _moving ? _limit : first + 1;
                if (end <= keep || (gaps.isNotEmpty && end <= gaps.last.$2))
                  continue;
                gaps.add((keep - hidden, end));
                hidden += end - keep;
              }
            }
            int sourceIndex(int slot) {
              int lo = 0, hi = gaps.length;
              while (lo < hi) {
                final mid = (lo + hi) ~/ 2;
                if (gaps[mid].$1 <= slot) {
                  lo = mid + 1;
                } else {
                  hi = mid;
                }
              }
              return lo == 0 ? slot : slot + gaps[lo - 1].$2 - gaps[lo - 1].$1;
            }

            // Discard zero-height slot estimates when expanding the last
            // collapsed group. Keep the feed and scroll controller intact.
            return SuperSliverList(
              key: ValueKey(deferPaging),
              delegate: SliverChildBuilderDelegate(
                (context, slot) {
                  if (removed != null && slot == removed) {
                    final old = change!.before!;
                    return SizeTransition(
                      key: ValueKey(old['id']),
                      sizeFactor: ReverseAnimation(progress),
                      child: FadeTransition(
                        opacity: ReverseAnimation(progress),
                        child: IgnorePointer(
                          child: TransactionTile(
                            options: tiles,
                            transaction: old,
                            iconKey: state.categoryIcons[old['category_id']],
                            formatter: formatter,
                            categoryName:
                                state.categoryMap[old['category_id']] ??
                                'Unknown',
                          ),
                        ),
                      ),
                    );
                  }
                  final index = sourceIndex(
                    removed != null && slot > removed ? slot - 1 : slot,
                  );
                  if (index >= feed.length) {
                    if (feed.failures.contains(feed.pageCount))
                      return _Retry(onTap: () => feed.load(retry: true));
                    if (feed.more && deferPaging)
                      return Center(
                        child: CustomButtonOne(
                          text: 'Show more',
                          type: ButtonType.inline,
                          onTap: () => feed.load(),
                        ),
                      );
                    if (feed.more) feed.load();
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (feed.more &&
                      !deferPaging &&
                      index >= feed.length - TransactionFeed.pageSize ~/ 5) {
                    feed.load();
                  }
                  final date = DateTime.fromMillisecondsSinceEpoch(
                    feed.timeAt(index),
                  );
                  final prev = index == 0
                      ? null
                      : DateTime.fromMillisecondsSinceEpoch(
                          feed.timeAt(index - 1),
                        );
                  final month = scopeFor(
                    type,
                    DateFilter(date, DateFilterMode.month),
                    search: widget.search,
                    categories: match,
                    advanced: widget.advanced,
                    hour: widget.hour,
                  );
                  final day = scopeFor(
                    type,
                    DateFilter(date, DateFilterMode.day),
                    search: widget.search,
                    categories: match,
                    advanced: widget.advanced,
                    hour: widget.hour,
                  );
                  final monthStart =
                      prev == null || !DateUtils.isSameMonth(date, prev);
                  final dayStart =
                      prev == null || !DateUtils.isSameDay(date, prev);
                  final first = byDay
                      ? dayStart
                      : grouped
                      ? monthStart
                      : index == 0;
                  final nextDate = index + 1 >= feed.length
                      ? null
                      : DateTime.fromMillisecondsSinceEpoch(
                          feed.timeAt(index + 1),
                        );
                  final last =
                      nextDate == null ||
                      (grouped &&
                          (byDay
                              ? !DateUtils.isSameDay(date, nextDate)
                              : !DateUtils.isSameMonth(date, nextDate)));
                  final monthClosed =
                      showMonth && canCollapse && collapsed.contains(month);
                  final dayClosed =
                      byDay && canCollapse && collapsed.contains(day);
                  final movingMonth =
                      canCollapse && showMonth && _moving == month;
                  final movingDay = canCollapse && byDay && _moving == day;
                  final folding = movingMonth || movingDay;
                  final animate = folding && index < _limit;
                  final needsTile = animate
                      ? (!dayClosed || movingDay)
                      : (!folding && !monthClosed && !dayClosed);
                  final item = needsTile ? feed.at(index) : null;
                  final tx = item?.row;
                  if (item != null && tx == null) {
                    if (feed.failures.contains(item.page))
                      return _Retry(
                        onTap: () => feed.load(page: item.page, retry: true),
                      );
                    feed.load(page: item.page);
                    return SizedBox(
                      height: tiles.tileHeight + tiles.number(Option.spacing),
                    );
                  }

                  final id = tx?['id'] as String?;

                  Widget dayHeader() => _GroupHeader(
                    label: dayName(date, p.enabled(Option.relative)),
                    currency: currency,
                    scope: month,
                    day: date.day,
                    showAmount: p.enabled(Option.dailyNet),
                    closed: dayClosed,
                    progress: movingDay ? _fold : null,
                    onTap: canCollapse
                        ? () => toggle(day, index, tiles.tileHeight)
                        : null,
                  );
                  Widget tile() => TransactionSlidableTile(
                    tx: tx!,
                    iconKey: state.categoryIcons[tx['category_id']],
                    formatter: formatter,
                    categoryName:
                        state.categoryMap[tx['category_id']] ?? 'Unknown',
                    first: first,
                    last: last,
                    options: tiles,
                    gestures: gestures,
                    selecting: selected.isNotEmpty,
                    selected: selected.contains(id),
                    toggle: () => setState(() {
                      if (!selected.remove(id)) selected.add(id!);
                    }),
                  );
                  final column = Column(
                    key: ValueKey(id ?? (month, day)),
                    children: [
                      if (showMonth && monthStart)
                        _GroupHeader(
                          label: dateFilter?.mode == DateFilterMode.day
                              ? dayName(date, false)
                              : _monthFormat.format(date),
                          currency: currency,
                          scope: dateFilter?.mode == DateFilterMode.day
                              ? scope
                              : month,
                          showAmount: p.enabled(Option.monthlyNet),
                          closed: monthClosed,
                          progress: movingMonth ? _fold : null,
                          onTap: canCollapse
                              ? () => toggle(month, index, tiles.tileHeight)
                              : null,
                        ),
                      if (byDay && dayStart && !monthClosed && !movingMonth)
                        dayHeader(),
                      if (animate)
                        _reveal(
                          Column(
                            children: [
                              if (movingMonth && byDay && dayStart) dayHeader(),
                              if (!dayClosed || movingDay) tile(),
                            ],
                          ),
                        )
                      else if (!folding && !monthClosed && !dayClosed)
                        tile(),
                    ],
                  );

                  if (id == null || change?.after?['id'] != id) return column;
                  if (change!.before == null) {
                    return SizeTransition(
                      key: ValueKey(id),
                      sizeFactor: progress,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, -.12),
                          end: Offset.zero,
                        ).animate(progress),
                        child: FadeTransition(opacity: progress, child: column),
                      ),
                    );
                  }
                  return FadeTransition(
                    key: ValueKey(id),
                    opacity: progress.drive(Tween(begin: .35, end: 1.0)),
                    child: column,
                  );
                },
                childCount:
                    feed.length -
                    hidden +
                    (feed.more ? 1 : 0) +
                    (removed == null ? 0 : 1),
              ),
            );
          },
        );
        if (term.isEmpty && !state.refreshFailed && selected.isEmpty)
          return list;
        return SliverMainAxisGroup(
          slivers: [
            if (term.isNotEmpty)
              SliverToBoxAdapter(
                child: FutureBuilder<int>(
                  key: ValueKey(scope),
                  future: bloc.count(scope),
                  builder: (context, snapshot) => Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Text(
                      snapshot.hasData
                          ? '${snapshot.data} ${snapshot.data == 1 ? "result" : "results"}'
                          : '',
                      style: AppType.tileSubtitle,
                    ),
                  ),
                ),
              ),
            if (selected.isNotEmpty)
              PinnedHeaderSliver(
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Cancel selection',
                        onPressed: () => setState(selected.clear),
                        icon: const Icon(Icons.close),
                      ),
                      Expanded(
                        child: Text(
                          '${selected.length} selected',
                          style: AppType.tileTitle,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete selected',
                        onPressed: removeSelected,
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              ),
            if (state.refreshFailed)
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

// Critically damped return from the swipe threshold.
class _SettleCurve extends Curve {
  const _SettleCurve();
  static final spring = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 64, damping: 16),
    0,
    1,
    0,
  );
  @override
  double transformInternal(double t) {
    return spring.x(t) / spring.x(1);
  }
}

class _FeedView extends StatefulWidget {
  const _FeedView({
    required super.key,
    required this.feed,
    required this.builder,
  });
  final TransactionFeed feed;
  final Widget Function(BuildContext, FeedChange?, Animation<double>) builder;
  @override
  State<_FeedView> createState() => _FeedViewState();
}

class _FeedViewState extends State<_FeedView>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller =
      AnimationController(vsync: this, value: 1)..addStatusListener((status) {
        if (status == AnimationStatus.completed && change != null) {
          setState(() => change = null);
        }
      });
  late final progress = controller.drive(CurveTween(curve: Motion.ease));
  FeedChange? change;
  // Keep the last ready period attached while a new first page is pending.
  _FeedView? previous;
  bool get waiting =>
      widget.feed.length == 0 && widget.feed.more && !widget.feed.failed;
  void releasePrevious() {
    previous?.feed.removeListener(repaintPrevious);
    previous = null;
  }

  void repaintPrevious() => setState(() {});
  bool first = true;
  bool motionEnabled = false;
  @override
  void initState() {
    super.initState();
    widget.feed.addListener(refresh);
  }

  @override
  void didUpdateWidget(_FeedView old) {
    super.didUpdateWidget(old);
    if (old.feed != widget.feed) {
      old.feed.removeListener(refresh);
      widget.feed.addListener(refresh);
      if (!waiting) {
        releasePrevious();
      } else if (previous == null && (old.feed.length > 0 || !old.feed.more)) {
        previous = old;
        old.feed.addListener(repaintPrevious);
      }
      change = null;
      first = false;
      controller.value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    motionEnabled =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!motionEnabled) {
      controller.value = 1;
      change = null;
    }
  }

  void refresh() {
    if (previous != null) {
      if (waiting) return;
      releasePrevious();
      setState(() {});
      return;
    }
    final mutation = widget.feed.change;
    if (mutation == null && widget.feed.length == 0 && widget.feed.more) {
      change = null;
      first = true;
      controller.value = 1;
    }
    if (mutation != null || (first && widget.feed.length > 0)) {
      first = false;
      if (motionEnabled) {
        change = mutation;
        controller.duration = Motion.select(context);
        controller.forward(from: 0);
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    releasePrevious();
    widget.feed.removeListener(refresh);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (first && widget.feed.length > 0) {
      first = false;
      if (motionEnabled) {
        controller.duration = Motion.select(context);
        controller.forward(from: 0);
      }
    }
    return SliverFadeTransition(
      opacity: change == null ? progress : const AlwaysStoppedAnimation(1),
      sliver: SliverIgnorePointer(
        ignoring: previous != null,
        sliver: (previous ?? widget).builder(context, change, progress),
      ),
    );
  }
}

class _GroupHeader extends StatefulWidget {
  const _GroupHeader({
    required this.label,
    required this.currency,
    required this.scope,
    required this.showAmount,
    required this.closed,
    this.progress,
    this.day,
    this.onTap,
  });
  final String label;
  final AppCurrency currency;
  final Scope scope;
  final int? day;
  final Animation<double>? progress;
  final bool closed, showAmount;
  final VoidCallback? onTap;
  @override
  State<_GroupHeader> createState() => _GroupHeaderState();
}

class _GroupHeaderState extends State<_GroupHeader> {
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final bloc = context.read<TransactionBloc>();
    Widget amount(double value) => Text(
      '${value >= 0 ? "+" : ""}${widget.currency.moneyFormat().format(value)}',
      style: AppType.tileSubtitle.copyWith(
        color: value >= 0 ? c.income : c.expense,
      ),
    );
    Widget result<T>(AsyncSnapshot<T> snap, double Function(T) getValue) {
      if (snap.hasError)
        return IconButton(
          tooltip: 'Retry total',
          onPressed: () => setState(() {}),
          icon: const Icon(Icons.refresh),
        );
      return snap.hasData ? amount(getValue(snap.data as T)) : const Text('…');
    }

    return InkWell(
      onTap: widget.onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
        child: Row(
          children: [
            if (widget.onTap != null)
              RotationTransition(
                turns:
                    widget.progress?.drive(Tween<double>(begin: 0, end: .25)) ??
                    AlwaysStoppedAnimation<double>(widget.closed ? 0 : .25),
                child: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: c.onSurfaceVariant,
                ),
              ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                widget.label,
                style: widget.day == null
                    ? AppType.tileTitle
                    : AppType.tileSubtitle.copyWith(color: c.onSurfaceVariant),
              ),
            ),
            if (widget.showAmount)
              Flexible(
                fit: FlexFit.tight,
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: widget.day == null
                      ? FutureBuilder<double>(
                          future: bloc.month(widget.scope),
                          builder: (_, snap) => result(snap, (v) => v),
                        )
                      : FutureBuilder<MonthSummary>(
                          future: bloc.summary(widget.scope),
                          builder: (_, snap) =>
                              result(snap, (v) => v.days[widget.day] ?? 0),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Center(
    child: CustomButtonOne(
      onTap: onTap,
      icon: Icons.refresh,
      text: 'Retry loading transactions',
      type: ButtonType.inline,
    ),
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton(this.tiles);
  final Customization tiles;
  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Column(
      children: [
        for (int i = 0; i < 5; i++)
          Container(
            height: tiles.tileHeight,
            margin: tiles.tileMargin(i == 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(tiles.number(Option.radius)),
              color: Theme.of(context).colorScheme.surfaceContainer,
            ),
          ),
      ],
    ),
  );
}

class TransactionSlidableTile extends StatefulWidget {
  final bool first, last, selected, selecting;
  final Customization options, gestures;
  final VoidCallback toggle;
  final Map<String, Object?> tx;
  final String categoryName;
  final String? iconKey;
  final NumberFormat formatter;

  const TransactionSlidableTile({
    super.key,
    required this.first,
    required this.last,
    required this.options,
    required this.gestures,
    required this.selected,
    required this.selecting,
    required this.toggle,
    required this.tx,
    required this.categoryName,
    this.iconKey,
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
      final action =
          widget.gestures[_controller!.ratio < 0 ? Option.left : Option.right];
      _popupShown = true;
      _act(action);
      _controller!
          .close(duration: Motion.select(context), curve: const _SettleCurve())
          .whenComplete(() => _popupShown = false);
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
    final g = widget.gestures;
    final tile = TransactionTile(
      transaction: widget.tx,
      iconKey: widget.iconKey,
      formatter: widget.formatter,
      categoryName: widget.categoryName,
      options: widget.options,
      first: widget.first,
      last: widget.last,
      selected: widget.selected,
      onTap: widget.selecting ? widget.toggle : null,
      onLongPress: widget.selecting
          ? widget.toggle
          : g[Option.hold] == 'None'
          ? null
          : () => _act(g[Option.hold]),
    );
    if (_controller == null ||
        widget.selecting ||
        (g[Option.left] == 'None' && g[Option.right] == 'None'))
      return tile;
    ActionPane? pane(Object action) => action == 'None'
        ? null
        : ActionPane(
            motion: const StretchMotion(),
            extentRatio: .5,
            children: [
              Expanded(
                child: Center(
                  child: Icon(
                    switch (action) {
                      'Delete' => Iconsax.trash,
                      'Edit' => Iconsax.edit_2,
                      'Select' => Icons.check_circle_outline,
                      _ => Icons.info_outline,
                    },
                    color: action == 'Delete'
                        ? Colors.red
                        : Theme.of(context).colorScheme.tertiary,
                  ),
                ),
              ),
            ],
          );
    return Slidable(
      key: ValueKey(widget.tx['id']),
      controller: _controller,
      useTextDirection: false,
      startActionPane: pane(g[Option.right]),
      endActionPane: pane(g[Option.left]),
      child: tile,
    );
  }

  void _act(Object action) {
    if (widget.gestures.enabled(Option.haptics))
      HapticFeedback.selectionClick();
    switch (action) {
      case 'Delete':
        _showActionPopup(context, widget.tx);
      case 'Select':
        widget.toggle();
      case 'Edit':
        showModalBottomSheet(
          context: context,
          sheetAnimationStyle: Motion.sheet(context),
          isScrollControlled: true,
          backgroundColor: Theme.of(context).colorScheme.surface,
          builder: (_) =>
              EditTransactionSheet(transaction: transactionFromRow(widget.tx)),
        );
      case 'Details':
        showTransactionDetailsDialog(
          context,
          transaction: transactionFromRow(widget.tx),
          categoryName: widget.categoryName,
          agreement: widget.tx["agreement"] as String?,
        );
    }
  }

  void _showActionPopup(BuildContext context, Map<String, Object?> tx) {
    showModalBottomSheet(
      context: context,
      sheetAnimationStyle: Motion.sheet(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.settings.number(Option.corners)),
        ),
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
                  style: TextStyle(
                    fontSize: AppType.section,
                    fontWeight: FontWeight.bold,
                  ),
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
                      child: CustomButtonOne(
                        text: 'Cancel',
                        type: ButtonType.secondary,
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomButtonOne(
                        text: 'Delete',
                        type: ButtonType.danger,
                        onTap: () async {
                          final bloc = context.read<TransactionBloc>();
                          try {
                            await deleteTransaction(tx['id'] as String);
                          } on MoneyError catch (e) {
                            if (context.mounted)
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.message)),
                              );
                            return;
                          }
                          if (!bloc.isClosed)
                            bloc.add(
                              (tx['category_id'] as String).startsWith('loan-')
                                  ? const LoadTransactions()
                                  : TransactionDeleted(tx),
                            );
                          if (context.mounted) Navigator.pop(context);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
