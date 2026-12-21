import 'package:sqflite/sqflite.dart';
import 'ledger_queries.dart';
import '../Model/transaction_model.dart';

typedef Series = Map<int, double>;
typedef GoalPoint = ({String name, double held, double? target});

/// Chart amounts are in major currency units. Savings and opening balances
/// are stored in cents, while transaction amounts are already in major units.
class GraphReport {
  GraphReport(this.filter, {this.opening = 0, this.savedBefore = 0});
  final DateFilter? filter;
  final double opening, savedBefore;
  final Series income = {}, expenses = {}, savings = {};
  final Map<String, double> incomeAccounts = {},
      expenseAccounts = {},
      methods = {},
      recurrence = {};
  final Map<String, Series> categories = {};
  final Series principal = {}, adjustments = {};
  final Map<String, double> people = {}, interest = {};
  double priorDebt = 0;
  Series get outstanding {
    var balance = priorDebt;
    return {
      for (final k in buckets())
        k: balance += (adjustments[k] ?? 0) - (principal[k] ?? 0),
    };
  }

  Series get worth {
    final cash = cumulative(), debt = outstanding;
    return {for (final k in cash.keys) k: cash[k]! + debt[k]!};
  }

  final goals = <GoalPoint>[];

  void add(TxRow row) {
    final key = row['bucket'] as int;
    final amount = (row['total'] as num).toDouble();
    final credit = row['type'] == 'income';
    final movement = (row['principal'] as num?)?.toDouble() ?? 0;
    if (movement != 0)
      principal[key] = (principal[key] ?? 0) + (credit ? movement : -movement);
    final charge = (row['interest'] as num?)?.toDouble() ?? 0;
    final direction = credit ? 'Received' : 'Paid';
    if (charge > 0) interest[direction] = (interest[direction] ?? 0) + charge;
    if (amount == 0) return;
    void plus<K>(Map<K, double> map, K k) => map[k] = (map[k] ?? 0) + amount;
    plus(credit ? income : expenses, key);
    plus(credit ? incomeAccounts : expenseAccounts, row['account'] as String);
    if (!credit) {
      plus(methods, (row['method'] as String).toUpperCase());
      plus(recurrence, row['is_recurring'] == 1 ? 'Recurring' : 'Other');
      plus(
        categories.putIfAbsent(
          row['category_id'] as String,
          () => <int, double>{},
        ),
        key,
      );
    }
  }

  static double sum(Series s) => s.values.fold(0.0, (a, b) => a + b);
  double get net => sum(income) - sum(expenses);
  double get saved => savedBefore + sum(savings);
  String get interval => switch (filter?.mode) {
    null => 'Monthly',
    DateFilterMode.month => 'Daily',
    DateFilterMode.day => 'Hourly',
  };
  List<int> buckets({bool saving = false}) {
    final keys =
        (saving
              ? savings.keys.toList()
              : [
                  ...income.keys,
                  ...expenses.keys,
                  ...principal.keys,
                  ...adjustments.keys,
                ])
          ..sort();
    final date = filter?.date;
    if (date != null) {
      final now = DateTime.now();
      final thisMonth = date.year == now.year && date.month == now.month;
      final hourly = filter!.mode == DateFilterMode.day;
      var last = hourly
          ? (thisMonth && date.day == now.day ? now.hour : 23)
          : (thisMonth ? now.day : DateTime(date.year, date.month + 1, 0).day);
      if (keys.isNotEmpty && keys.last > last) last = keys.last;
      return [for (int i = hourly ? 0 : 1; i <= last; i++) i];
    }
    if (keys.isEmpty) return [];
    return [for (int i = keys.first; i <= keys.last; i++) i];
  }

  Series get flow => {
    for (final i in buckets()) i: (income[i] ?? 0) - (expenses[i] ?? 0),
  };
  Series cumulative({bool saving = false}) {
    double value = saving ? savedBefore : opening;
    final changes = saving ? savings : flow;
    return {
      for (final i in buckets(saving: saving))
        i: value += (changes[i] ?? 0) + (saving ? 0 : principal[i] ?? 0),
    };
  }
}

Future<GraphReport> readGraphReport(
  DatabaseExecutor db,
  DateFilter? filter,
) async {
  final scope = scopeFor(null, filter);
  final args = scope.start == null ? <Object?>[] : [scope.start, scope.end];
  String range(String col) => args.isEmpty ? '' : 'WHERE $col>=? AND $col<?';
  String bucket(String col) {
    final time = "$col/1000.0,'unixepoch','localtime'";
    if (filter == null) {
      return "(strftime('%Y',$time)*12+strftime('%m',$time)-1)";
    }
    final format = filter.mode == DateFilterMode.day ? '%H' : '%d';
    return "CAST(strftime('$format',$time) AS INTEGER)";
  }

  final prior = (await db.rawQuery(
    """
    SELECT (SELECT COALESCE(SUM(opening),0) FROM accounts)/100.0 +
    (SELECT COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE -amount END),0)
     FROM transactions WHERE transaction_timestamp<?) opening,
    (SELECT COALESCE(SUM(amount),0) FROM savings_entries WHERE at<?)/100.0 saved
  """,
    [scope.start, scope.start],
  )).single;
  final report = GraphReport(
    filter,
    opening: (prior['opening'] as num).toDouble(),
    savedBefore: (prior['saved'] as num).toDouble(),
  );
  final rows = await db.rawQuery("""
    SELECT ${bucket('t.transaction_timestamp')} bucket,t.type,t.category_id,t.method,t.is_recurring,
      COALESCE(a.name,'Unknown account') account,SUM(t.operating) total,SUM(t.amount-t.operating) principal,SUM(COALESCE(t.charge,0))/100.0 interest
    FROM loan_movements t LEFT JOIN accounts a ON a.id=t.account_id
    ${range('t.transaction_timestamp')}
    GROUP BY bucket,t.type,t.category_id,t.method,t.is_recurring,t.account_id
  """, args);
  for (final row in rows) {
    report.add(row);
  }
  // A write-off removes the remaining claim or liability without moving cash.
  final debts = await db.rawQuery(
    """
    SELECT l.person,u.name,l.written,${bucket('l.written')} bucket,t.type direction,
      SUM(CASE WHEN m.type='expense' THEN 1 ELSE -1 END * (m.amount-m.operating)) balance,
      SUM(CASE WHEN m.transaction_timestamp<? THEN (CASE WHEN m.type='expense' THEN 1 ELSE -1 END)*(m.amount-m.operating) ELSE 0 END) prior
    FROM loans l JOIN loan_people u ON u.id=l.person JOIN transactions t ON t.id=l.id
      JOIN loan_movements m ON m.agreement=l.id
    WHERE (? IS NULL OR m.transaction_timestamp<?) GROUP BY l.id
  """,
    [scope.start, scope.end, scope.end],
  );
  final labels = <String, String>{};
  for (final row in debts) {
    final written = row['written'] as int?;
    if (written != null && scope.start != null && written < scope.start!)
      continue;
    report.priorDebt += (row['prior'] as num).toDouble();
    final balance = (row['balance'] as num).toDouble();
    if (balance.abs() < .005) continue;
    if (written != null && (scope.end == null || written < scope.end!)) {
      final k = row['bucket'] as int;
      report.adjustments[k] = (report.adjustments[k] ?? 0) - balance;
    } else {
      final id = row['person'] as String;
      final label = labels.putIfAbsent(id, () {
        final base = row['name'] as String;
        var name = base, n = 1;
        while (labels.containsValue(name)) {
          name = '$base (${++n})';
        }
        return name;
      });
      final key = '$label / ${balance > 0 ? "Receive" : "Repay"}';
      report.people[key] = (report.people[key] ?? 0) + balance.abs();
    }
  }
  final savings = await db.rawQuery("""
    SELECT ${bucket('at')} bucket,SUM(amount)/100.0 total FROM savings_entries
    ${range('at')} GROUP BY bucket
  """, args);
  for (final row in savings) {
    report.savings[row['bucket'] as int] = (row['total'] as num).toDouble();
  }
  final goals = await db.rawQuery(
    """
    SELECT g.name,g.target,COALESCE(SUM(e.amount),0) held
    FROM savings_goals g LEFT JOIN savings_entries e ON e.goal=g.id AND (? IS NULL OR e.at<?)
    WHERE (? IS NULL OR g.start<?) AND (g.status!='archived' OR e.id IS NOT NULL)
    GROUP BY g.id ORDER BY held DESC,g.name
  """,
    [
      scope.end,
      scope.end,
      scope.end,
      scope.end == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(scope.end!).toIso8601String(),
    ],
  );
  for (final row in goals) {
    final target = row['target'] as int?;
    report.goals.add((
      name: row['name'] as String,
      held: (row['held'] as int) / 100,
      target: target == null ? null : target / 100,
    ));
  }
  return report;
}
