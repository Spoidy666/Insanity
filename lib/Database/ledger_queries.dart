import 'package:sqflite/sqflite.dart';
import '../Model/transaction_model.dart';

typedef TxRow = Map<String, Object?>;
typedef Cursor = ({int time, String id});
typedef Scope = ({String? type, int? start, int? end});
typedef Totals = ({
  double cash,
  double card,
  double upi,
  double income,
  double expense,
});

Cursor cursorOf(TxRow row) =>
    (time: row['transaction_timestamp'] as int, id: row['id'] as String);
int compareKeys(Cursor a, Cursor b) =>
    a.time == b.time ? b.id.compareTo(a.id) : b.time.compareTo(a.time);

Scope scopeFor(String? type, DateFilter? filter) {
  if (filter == null) return (type: type, start: null, end: null);
  final date = filter.date;
  final byDay = filter.mode == DateFilterMode.day;
  final day = byDay ? date.day : 1;
  return (
    type: type,
    start: DateTime(date.year, date.month, day).millisecondsSinceEpoch,
    end: DateTime(
      date.year,
      date.month + (byDay ? 0 : 1),
      byDay ? day + 1 : 1,
    ).millisecondsSinceEpoch,
  );
}

extension Matches on Scope {
  bool includes(TxRow row) {
    final t = row['transaction_timestamp'] as int;
    return (type == null || row['type'] == type) &&
        (start == null || (t >= start! && t < end!));
  }
}

class _Where {
  final clauses = <String>[];
  final args = <Object?>[];
  _Where(Scope scope) {
    if (scope.type != null) {
      clauses.add('type = ?');
      args.add(scope.type);
    }
    if (scope.start != null) {
      clauses.add('transaction_timestamp >= ? AND transaction_timestamp < ?');
      args.addAll([scope.start, scope.end]);
    }
  }
  String get sql => clauses.isEmpty ? '' : 'WHERE ${clauses.join(" AND ")}';
}

class LedgerQueries {
  final DatabaseExecutor db;
  LedgerQueries(this.db);

  Future<List<TxRow>> rows(Scope scope, Cursor? after, int limit) {
    final w = _Where(scope);
    if (after != null) {
      // Use an inclusive index bound plus a tie-breaker, including on older Android SQLite.
      w.clauses.add(
        'transaction_timestamp <= ? AND (transaction_timestamp < ? OR id < ?)',
      );
      w.args.addAll([after.time, after.time, after.id]);
    }
    return db.rawQuery(
      '''SELECT id,title,amount,type,method,category_id,transaction_timestamp,notes,created_at
 FROM transactions ${w.sql} ORDER BY transaction_timestamp DESC,id DESC LIMIT ?''',
      [...w.args, limit],
    );
  }

  Future<List<TxRow>> exportPage(Cursor? cursor) {
    final where = cursor == null
        ? ''
        : 'WHERE t.transaction_timestamp>=? AND (t.transaction_timestamp>? OR t.id>?)';
    return db.rawQuery(
      """SELECT t.id,t.title,IFNULL(c.name,'Unknown') category,t.notes,t.amount,t.type,t.method,t.transaction_timestamp
 FROM transactions t LEFT JOIN categories c ON c.id=t.category_id
 $where ORDER BY t.transaction_timestamp ASC,t.id ASC LIMIT 1000""",
      cursor == null ? [] : [cursor.time, cursor.time, cursor.id],
    );
  }

  Future<Totals> totals() async {
    final result = await db.rawQuery(
      '''SELECT
 SUM(CASE WHEN method='cash' THEN signed ELSE 0 END) cash,
 SUM(CASE WHEN method='card' THEN signed ELSE 0 END) card,
 SUM(CASE WHEN method='upi' THEN signed ELSE 0 END) upi,
 SUM(CASE WHEN type='income' THEN amount ELSE 0 END) income,
 SUM(CASE WHEN type='expense' THEN amount ELSE 0 END) expense
 FROM (SELECT method,type,amount,CASE WHEN type='income' THEN amount ELSE -amount END signed FROM transactions)''',
    );
    double read(String key) => (result.single[key] as num?)?.toDouble() ?? 0;
    return (
      cash: read('cash'),
      card: read('card'),
      upi: read('upi'),
      income: read('income'),
      expense: read('expense'),
    );
  }

  Future<double> net(Scope scope) async {
    final w = _Where(scope);
    final result = await db.rawQuery(
      "SELECT SUM(CASE WHEN type='income' THEN amount ELSE -amount END) net FROM transactions ${w.sql}",
      w.args,
    );
    return (result.single['net'] as num?)?.toDouble() ?? 0;
  }

  Future<Map<String, double>> categories(Scope scope) async {
    final w = _Where(scope);
    final rows = await db.rawQuery(
      'SELECT category_id,SUM(amount) total FROM transactions ${w.sql} GROUP BY category_id ORDER BY MAX(transaction_timestamp) DESC,category_id',
      w.args,
    );
    return {
      for (final r in rows)
        r['category_id'] as String: (r['total'] as num).toDouble(),
    };
  }

  Future<Map<int, double>> series(Scope scope) async {
    final w = _Where(scope);
    final part = scope.start == null ? '%m' : '%d';
    final rows = await db.rawQuery(
      """SELECT CAST(strftime('$part',transaction_timestamp/1000.0,'unixepoch','localtime') AS INTEGER) bucket,
 SUM(amount) total FROM transactions ${w.sql} GROUP BY bucket""",
      w.args,
    );
    final month = scope.start == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(scope.start!);
    final count = month == null
        ? 12
        : DateTime(month.year, month.month + 1, 0).day;
    final data = <int, double>{for (var i = 1; i <= count; i++) i: 0};
    for (final row in rows) {
      if (row['bucket'] != null)
        data[row['bucket'] as int] = (row['total'] as num).toDouble();
    }
    return data;
  }
}
