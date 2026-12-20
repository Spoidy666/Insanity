import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../../Database/ledger_queries.dart';

typedef FeedChange = ({TxRow? before, TxRow? after, int? removedIndex});

class _Page {
  _Page(this.rows, this.start)
    : count = rows!.length,
      end = cursorOf(rows.last),
      times = timestamps(rows);
  static Int64List timestamps(List<TxRow> rows) =>
      Int64List.fromList([for (final row in rows) cursorOf(row).time]);
  // Keep dates available to collapsed headers after the payload is evicted.
  Int64List times;
  int get lastTime => times.last;
  List<TxRow>? rows;
  int count, start;
  final Cursor end;
}

/// Keeps only a few pages of payload. Boundaries remain available for scrolling back.
class TransactionFeed extends ChangeNotifier {
  TransactionFeed(this.scope, this.query);
  final Scope scope;
  final LedgerQueries query;
  static const pageSize = 25;
  final _pages = <_Page>[];
  final _resident = <_Page>{};
  final _loading = <int>{};
  final failures = <int>{};
  // Available only during the notification for a committed row mutation.
  FeedChange? _change;
  FeedChange? get change => _change;
  int _generation = 0;
  bool more = true;
  int length = 0;
  int get pageCount => _pages.length;
  int get residentPages => _resident.length;
  bool get active => hasListeners;
  bool get loading => _loading.isNotEmpty;
  bool get failed => failures.isNotEmpty;

  int _pageFor(Cursor key) {
    int lo = 0, hi = _pages.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (compareKeys(key, _pages[mid].end) <= 0) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }

  void _touch(_Page page) {
    if (_resident.lastOrNull == page) return;
    _resident.remove(page);
    _resident.add(page);
    while (_resident.length > 6) {
      _evict();
    }
  }

  void _evict() {
    final page = _resident.first;
    _resident.remove(page);
    page.rows = null;
  }

  void trim() {
    while (_resident.length > 2) {
      _evict();
    }
  }

  int _block(int index) {
    if (index < 0 || index >= length) throw RangeError.index(index, this);
    int low = 0, high = _pages.length;
    while (low + 1 < high) {
      final mid = (low + high) ~/ 2;
      if (_pages[mid].start <= index) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return low;
  }

  int timeAt(int index) {
    final p = _pages[_block(index)];
    return p.times[index - p.start];
  }

  int firstBefore(int timestamp) {
    int lo = 0, hi = length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (timeAt(mid) >= timestamp) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  ({TxRow? row, int? previousTime, int page}) at(int index) {
    final i = _block(index);
    final p = _pages[i];
    final rows = p.rows;
    if (rows == null) return (row: null, previousTime: null, page: i);
    _touch(p);
    final local = index - p.start;
    return (
      row: rows[local],
      previousTime: local > 0
          ? cursorOf(rows[local - 1]).time
          : i == 0
          ? null
          : _pages[i - 1].lastTime,
      page: i,
    );
  }

  // Fold short refills into the tail so repeated deletes cannot create
  // dozens of one-row pages competing for the same cache slots.
  void _append(List<TxRow> rows) {
    final tail = _pages.lastOrNull;
    final previous = tail?.rows;
    if (tail != null &&
        previous != null &&
        previous.length + rows.length <= pageSize) {
      _pages.removeLast();
      _resident.remove(tail);
      length -= previous.length;
      rows = [...previous, ...rows];
    }
    final block = _Page(rows, length);
    _pages.add(block);
    length += block.count;
    _touch(block);
  }

  Future<void> load({int? page, bool retry = false}) async {
    final i = page ?? _pages.length;
    if (i < 0 || i > _pages.length || (!retry && failures.contains(i))) return;
    final append = i == _pages.length;
    if (append ? !more : _pages[i].rows != null) return;
    if (!_loading.add(i)) return;
    final generation = _generation;
    if (retry) {
      failures.remove(i);
      notifyListeners();
    }
    try {
      final count = append
          ? (length < pageSize ? pageSize - length : pageSize)
          : _pages[i].count;
      final rows = await query.rows(
        scope,
        i == 0 ? null : _pages[i - 1].end,
        count + (append ? 1 : 0),
      );
      if (generation != _generation) return;
      if (append) {
        more = rows.length > count;
        if (rows.isNotEmpty) {
          _append(rows.take(count).toList());
        }
      } else {
        if (rows.length != count) {
          reset();
          return;
        }
        final block = _pages[i];
        block.rows = rows.toList();
        block.times = _Page.timestamps(rows);
        _touch(block);
      }
    } catch (e) {
      if (generation == _generation) failures.add(i);
    } finally {
      if (generation == _generation) {
        _loading.remove(i);
        notifyListeners();
      }
    }
  }

  void reset() {
    _generation++;
    _loading.clear();
    _pages.clear();
    _resident.clear();
    failures.clear();
    more = true;
    length = 0;
    if (hasListeners) load();
    notifyListeners();
  }

  // Each block covers a stable key range, even if its final row was deleted.
  void apply(TxRow? before, TxRow? after) {
    if (before == null && after == null) {
      reset();
      return;
    }
    final remove = before != null && scope.includes(before);
    final insert = after != null && scope.includes(after);
    if (!remove && !insert) return;
    if ((_pages.isEmpty && more) || loading || failed) {
      reset();
      return;
    }
    int? removedIndex;
    final oldIndex = remove ? _pageFor(cursorOf(before)) : -1;
    final newIndex = insert ? _pageFor(cursorOf(after)) : -1;
    for (final i in {oldIndex, newIndex}) {
      if (i < 0 || i >= _pages.length) continue;
      final p = _pages[i];
      final rows = p.rows;
      if (rows == null || p.count >= pageSize * 2) {
        reset();
        return;
      }
      if (i == oldIndex) {
        final index = rows.indexWhere((r) => r['id'] == before!['id']);
        if (index < 0) {
          reset();
          return;
        }
        removedIndex = p.start + index;
        rows.removeAt(index);
        length--;
      }
      if (i == newIndex) {
        if (rows.any((r) => r["id"] == after!["id"])) {
          reset();
          return;
        }
        final index = rows.indexWhere(
          (r) => compareKeys(cursorOf(after!), cursorOf(r)) < 0,
        );
        rows.insert(index < 0 ? rows.length : index, after!);
        length++;
      }
      p.count = rows.length;
      p.times = _Page.timestamps(rows);
    }
    if (newIndex == _pages.length && !more) {
      _append([after!]);
    }
    _pages.removeWhere((p) {
      if (p.count > 0) return false;
      _resident.remove(p);
      return true;
    });
    var start = 0;
    for (final p in _pages) {
      p.start = start;
      start += p.count;
    }
    if (more && length < pageSize) load();
    _change = (
      before: remove ? before : null,
      after: insert ? after : null,
      removedIndex: removedIndex,
    );
    try {
      notifyListeners();
    } finally {
      _change = null;
    }
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
