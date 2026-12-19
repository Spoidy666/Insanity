import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'transaction__event.dart';
import 'transaction_state.dart';
import 'transaction_feed.dart';
import '../../Database/database_helper.dart';
import '../../Database/ledger_queries.dart';

/// Sharing in-flight futures also coalesces simultaneous pie and bar requests.
class _Results<T> {
  final _entries = <Scope, Future<T>>{};
  Future<T> read(Scope key, Future<T> Function(Scope) query) {
    final hit = _entries.remove(key);
    if (hit != null) return _entries[key] = hit;
    if (_entries.length >= 24) _entries.remove(_entries.keys.first);
    late final Future<T> future;
    future = query(key).catchError((Object error, StackTrace stack) {
      if (identical(_entries[key], future)) _entries.remove(key);
      Error.throwWithStackTrace(error, stack);
    });
    return _entries[key] = future;
  }

  void invalidate([TransactionEvent? event]) {
    _entries.removeWhere(
      (scope, _) =>
          event == null ||
          event is LoadTransactions ||
          (event.before != null && scope.includes(event.before!)) ||
          (event.after != null && scope.includes(event.after!)),
    );
  }
}

class TransactionBloc extends Bloc<TransactionEvent, TransactionState>
    with WidgetsBindingObserver {
  TransactionBloc({LedgerQueries? queries})
    : query = queries ?? LedgerQueries(ledgerDatabase),
      super(TransactionLoading()) {
    WidgetsBinding.instance.addObserver(this);
    on<TransactionEvent>(
      _load,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }
  final LedgerQueries query;
  List<TxRow>? _categoryRows;
  Map<String, String> _names = const {};
  final _feeds = <Scope, TransactionFeed>{};
  final _months = _Results<double>();
  final _categories = _Results<Map<String, double>>();
  final _series = _Results<Map<int, double>>();

  Future<double> month(Scope scope) => _months.read(scope, query.net);
  Future<Map<String, double>> categories(Scope scope) =>
      _categories.read(scope, query.categories);
  Future<Map<int, double>> series(Scope scope) =>
      _series.read(scope, query.series);

  TransactionFeed feed(Scope scope) {
    final existing = _feeds.remove(scope);
    if (existing != null) {
      if (existing.length == 0 && existing.more && !existing.failed)
        existing.load();
      return _feeds[scope] = existing;
    }
    if (_feeds.length >= 6) {
      final victim = _feeds.keys
          .where((key) => !_feeds[key]!.active)
          .firstOrNull;
      if (victim != null) _feeds.remove(victim)?.dispose();
    }
    return _feeds[scope] = TransactionFeed(scope, query)..load();
  }

  Future<void> _load(
    TransactionEvent event,
    Emitter<TransactionState> emit,
  ) async {
    final previous = state;
    bool changed(String key) =>
        event is! TransactionUpdated || event.before![key] != event.after![key];
    final valueChanged = changed('amount') || changed('type');
    final periodChanged = valueChanged || changed('transaction_timestamp');
    if (periodChanged) {
      _months.invalidate(event);
      _series.invalidate(event);
    }
    if (periodChanged || changed('category_id')) _categories.invalidate(event);
    for (final feed in _feeds.values) {
      feed.apply(event.before, event.after);
    }
    try {
      final totals =
          previous is TransactionLoaded &&
              !previous.refreshFailed &&
              !valueChanged &&
              !changed('method')
          ? previous.totals
          : await query.totals();
      final categories = await getAllCategories();
      if (!identical(categories, _categoryRows)) {
        _names = {
          for (final c in categories) c['id'] as String: c['name'] as String,
        };
        _categoryRows = categories;
      }
      emit(TransactionLoaded(totals, _names));
    } catch (_) {
      emit(
        previous is TransactionLoaded
            ? TransactionLoaded(
                previous.totals,
                previous.categoryMap,
                refreshFailed: true,
              )
            : TransactionFailure(),
      );
    }
  }

  @override
  void didHaveMemoryPressure() {
    _months.invalidate();
    _categories.invalidate();
    _series.invalidate();
    invalidateCategories();
    _categoryRows = null;
    _feeds.removeWhere((key, feed) {
      if (feed.active) {
        feed.trim();
        return false;
      }
      feed.dispose();
      return true;
    });
  }

  @override
  Future<void> close() async {
    WidgetsBinding.instance.removeObserver(this);
    await super.close();
    for (final feed in _feeds.values) {
      feed.dispose();
    }
  }
}
