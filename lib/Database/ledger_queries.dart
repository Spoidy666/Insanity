import 'package:equatable/equatable.dart';
import 'package:sqflite/sqflite.dart';
import '../Model/transaction_model.dart';

typedef TxRow = Map<String, Object?>;
typedef Cursor = ({int time, String id});

class CategoryMatch extends Equatable {
  final Set<String> ids;
  CategoryMatch(Iterable<String> values) : ids = Set.unmodifiable(values);
  @override
  List<Object> get props => [ids];
}

class LedgerFilter extends Equatable {
  const LedgerFilter({this.categoryIds = const {}, this.methods = const {}});
  final Set<String> categoryIds, methods;
  int get count => categoryIds.length + methods.length;
  bool accepts(TxRow row) =>
      (categoryIds.isEmpty || categoryIds.contains(row['category_id'])) &&
      (methods.isEmpty || methods.contains(row['method']));
  @override
  List<Object> get props => [categoryIds, methods];
}

typedef Scope = ({
  LedgerFilter advanced,
  String? type,
  int? start,
  int? end,
  String search,
  CategoryMatch? categories,
  int? hour,
});
typedef MonthSummary = ({
  double income,
  double expense,
  double largest,
  Map<int, double> days,
});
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

Scope scopeFor(
  String? type,
  DateFilter? filter, {
  String search = "",
  LedgerFilter advanced = const LedgerFilter(),
  CategoryMatch? categories,
  int? hour,
}) {
  if (filter == null)
    return (
      type: type,
      start: null,
      end: null,
      categories: categories,
      advanced: advanced,
      hour: hour,
      search: search,
    );
  final date = filter.date;
  final byDay = filter.mode == DateFilterMode.day;
  final day = byDay ? date.day : 1;
  return (
    categories: categories,
    advanced: advanced,
    hour: hour,
    search: search,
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
    if (!advanced.accepts(row)) return false;
    final matchesCategory =
        categories?.ids.contains(row['category_id']) ?? false;
    if (search.isEmpty && categories != null && !matchesCategory) return false;
    if (search.isNotEmpty &&
        !matchesCategory &&
        !['title', 'notes'].any(
          (k) => ((row[k] as String?) ?? '').toLowerCase().contains(
            search.toLowerCase(),
          ),
        ))
      return false;
    final t = row['transaction_timestamp'] as int;
    if (hour != null && DateTime.fromMillisecondsSinceEpoch(t).hour != hour)
      return false;
    return (type == null || row['type'] == type) &&
        (start == null || (t >= start! && t < end!));
  }
}

class _Where {
  final clauses = <String>[];
  final args = <Object?>[];
  _Where(Scope scope) {
    final matches = <String>[];
    if (scope.search.isNotEmpty) {
      matches.add(
        "instr(lower(title),lower(?))>0 OR instr(lower(coalesce(notes,'')),lower(?))>0",
      );
      args.addAll([scope.search, scope.search]);
    }
    final ids = scope.categories?.ids;
    if (ids != null) {
      matches.add('category_id IN (${List.filled(ids.length, '?').join(',')})');
      args.addAll(ids);
    }
    if (matches.isNotEmpty) clauses.add('(${matches.join(" OR ")})');
    void restrict(String column, Set<String> values) {
      if (values.isEmpty) return;
      clauses.add('$column IN (${List.filled(values.length, "?").join(",")})');
      args.addAll(values);
    }

    restrict('category_id', scope.advanced.categoryIds);
    restrict('method', scope.advanced.methods);
    if (scope.hour != null) {
      clauses.add(
        "CAST(strftime('%H',transaction_timestamp/1000.0,'unixepoch','localtime') AS INTEGER) = ?",
      );
      args.add(scope.hour);
    }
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

  Future<int> count(Scope scope) async {
    final w = _Where(scope);
    return (await db.rawQuery(
          'SELECT COUNT(*) n FROM transactions ${w.sql}',
          w.args,
        )).single['n']
        as int;
  }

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
      '''SELECT id,title,amount,type,method,account_id,category_id,transaction_timestamp,notes,created_at,agreement
 FROM loan_movements ${w.sql} ORDER BY transaction_timestamp DESC,id DESC LIMIT ?''',
      [...w.args, limit],
    );
  }

  Future<List<TxRow>> exportPage(Cursor? cursor) {
    final where = cursor == null
        ? ''
        : 'WHERE t.transaction_timestamp>=? AND (t.transaction_timestamp>? OR t.id>?)';
    return db.rawQuery(
      """SELECT t.id,t.title,IFNULL(c.name,'Unknown') category,t.notes,t.amount,t.type,t.method,t.transaction_timestamp,a.name account,a.kind account_kind
 FROM transactions t LEFT JOIN categories c ON c.id=t.category_id LEFT JOIN accounts a ON a.id=t.account_id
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
 FROM (SELECT method,type,operating amount,CASE WHEN type='income' THEN amount ELSE -amount END signed FROM loan_movements)''',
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

  // One bounded query supplies all visible day headers and the Home summary.
  Future<MonthSummary> summary(Scope scope) async {
    final w = _Where(scope);
    final rows = await db.rawQuery(
      """SELECT CAST(strftime('%d',transaction_timestamp/1000.0,'unixepoch','localtime') AS INTEGER) day,
      SUM(CASE WHEN type='income' THEN amount ELSE 0 END) income,
      SUM(CASE WHEN type='expense' THEN amount ELSE 0 END) expense,
      MAX(CASE WHEN type='expense' THEN amount ELSE 0 END) largest
      FROM operating_transactions ${w.sql} GROUP BY day""",
      w.args,
    );
    final days = <int, double>{};
    double income = 0, expense = 0, largest = 0;
    for (final row in rows) {
      final i = (row['income'] as num).toDouble(),
          e = (row['expense'] as num).toDouble(),
          max = (row['largest'] as num).toDouble();
      income += i;
      expense += e;
      if (max > largest) largest = max;
      days[row['day'] as int] = i - e;
    }
    return (income: income, expense: expense, largest: largest, days: days);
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
      'SELECT category_id,SUM(amount) total FROM operating_transactions ${w.sql} GROUP BY category_id ORDER BY MAX(transaction_timestamp) DESC,category_id',
      w.args,
    );
    return {
      for (final r in rows)
        r['category_id'] as String: (r['total'] as num).toDouble(),
    };
  }

  Future<Map<int, double>> series(Scope scope) async {
    final w = _Where(scope);
    final start = scope.start == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(scope.start!);
    final hourly =
        start != null &&
        scope.end ==
            DateTime(
              start.year,
              start.month,
              start.day + 1,
            ).millisecondsSinceEpoch;
    const local = "transaction_timestamp/1000.0,'unixepoch','localtime'";
    final bucket = start == null
        ? "(strftime('%Y',$local)*12+strftime('%m',$local)-1)"
        : "CAST(strftime('${hourly ? '%H' : '%d'}',$local) AS INTEGER)";
    final rows = await db.rawQuery(
      'SELECT $bucket bucket,SUM(amount) total FROM operating_transactions ${w.sql} GROUP BY bucket ORDER BY bucket',
      w.args,
    );
    if (rows.isEmpty) return {};
    final first = start == null
        ? rows.first['bucket'] as int
        : hourly
        ? 0
        : 1;
    final last = start == null
        ? rows.last['bucket'] as int
        : hourly
        ? 23
        : DateTime(start.year, start.month + 1, 0).day;
    return {
      for (int i = first; i <= last; i++) i: 0.0,
      for (final r in rows) r['bucket'] as int: (r['total'] as num).toDouble(),
    };
  }
}
