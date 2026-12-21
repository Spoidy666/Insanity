import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../Model/savings.dart';
import 'savings_store.dart';

Future<void> migrateRecurring(DatabaseExecutor db) async {
  await db.execute("""CREATE TABLE IF NOT EXISTS schedules(
 id TEXT PRIMARY KEY, title TEXT NOT NULL, amount INTEGER NOT NULL CHECK(amount>0),
 type TEXT NOT NULL, method TEXT NOT NULL, account TEXT NOT NULL REFERENCES accounts(id),
 category TEXT REFERENCES categories(id) ON DELETE SET NULL, start TEXT NOT NULL,
 unit TEXT NOT NULL, step INTEGER NOT NULL CHECK(step>0), automatic INTEGER NOT NULL,
 cursor INTEGER NOT NULL DEFAULT 0, paused INTEGER NOT NULL DEFAULT 0)""");
  await db.execute("""CREATE TABLE IF NOT EXISTS occurrences(
 schedule TEXT NOT NULL REFERENCES schedules(id) ON DELETE CASCADE, due TEXT NOT NULL,
 state TEXT NOT NULL, amount INTEGER NOT NULL, PRIMARY KEY(schedule,due))""");
  await db.execute(
    "CREATE INDEX IF NOT EXISTS pending_dates ON occurrences(state,due)",
  );
  await db.execute(
    "CREATE TABLE IF NOT EXISTS alert_options(key TEXT PRIMARY KEY,value INTEGER NOT NULL)",
  );
  await db.execute(
    "CREATE TABLE IF NOT EXISTS alert_log(key TEXT PRIMARY KEY,sent TEXT NOT NULL)",
  );
}

String iso(DateTime d) => d.toIso8601String().split('T').first;
DateTime dueDate(DateTime anchor, String unit, int step, int index) {
  final n = step * index;
  if (unit == 'day' || unit == 'week')
    return DateTime(
      anchor.year,
      anchor.month,
      anchor.day + n * (unit == 'week' ? 7 : 1),
    );
  final month = anchor.month + n * (unit == 'year' ? 12 : 1);
  return DateTime(
    anchor.year,
    month,
    min(anchor.day, DateTime(anchor.year, month + 1, 0).day),
  );
}

DateTime dueFor(RowData r, int index) => dueDate(
  DateTime.parse(r['start'] as String),
  r['unit'] as String,
  r['step'] as int,
  index,
);
int? parseMoney(String text) {
  final parts = text.trim().split('.');
  if (!RegExp(r'^[0-9]{1,12}([.][0-9]{1,2})?$').hasMatch(text.trim()))
    return null;
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}

class RecurringStore {
  final Database db;
  RecurringStore(this.db);
  Future<List<RowData>> rules() => db.rawQuery(
    'SELECT s.*,a.name accountName,c.name categoryName FROM schedules s JOIN accounts a ON a.id=s.account LEFT JOIN categories c ON c.id=s.category ORDER BY paused,title',
  );
  Future<List<RowData>> timeline() => db.rawQuery(
    """SELECT s.*,o.due,o.amount actual,o.state,a.name accountName FROM occurrences o JOIN schedules s ON s.id=o.schedule JOIN accounts a ON a.id=s.account WHERE o.state IN ('pending','blocked','upcoming') AND s.paused=0 ORDER BY o.due,s.title""",
  );
  void _validate(RowData fields) {
    requireMoney(
      (fields['title'] as String).trim().isNotEmpty &&
          (fields['amount'] as int) > 0,
      'Enter a name and positive amount.',
    );
    requireMoney(
      (fields['step'] as int) > 0 &&
          const {'day', 'week', 'month', 'year'}.contains(fields['unit']),
      'Invalid interval.',
    );
  }

  Future<void> add(RowData fields) async {
    _validate(fields);
    await db.insert('schedules', {'id': const Uuid().v4(), ...fields});
  }

  Future<void> edit(RowData original, RowData fields) => db.transaction((
    tx,
  ) async {
    _validate(fields);
    final id = original['id'];
    final rows = await tx.query('schedules', where: 'id=?', whereArgs: [id]);
    requireMoney(
      rows.length == 1 &&
          rows.single.entries.every((e) => original[e.key] == e.value),
      'Schedule changed. Reopen it and try again.',
    );
    final timing = [
      'start',
      'step',
      'unit',
    ].any((key) => fields[key] != original[key]);
    if (timing) {
      requireMoney(
        !dueFor(fields, 0).isBefore(dayOnly(DateTime.now())),
        'Choose today or later for the next date.',
      );
      // Keep posted, skipped and review markers, even on a new cadence.
      await tx.delete(
        'occurrences',
        where: "schedule=? AND state='upcoming'",
        whereArgs: [id],
      );
    }
    if (fields['amount'] != original['amount']) {
      // Respect amounts explicitly changed for a single occurrence.
      await tx.update(
        'occurrences',
        {'amount': fields['amount']},
        where:
            "schedule=? AND amount=? AND state IN ('upcoming','pending','blocked')",
        whereArgs: [id, original['amount']],
      );
    }
    await tx.update(
      'schedules',
      {...fields, if (timing) 'cursor': 0},
      where: 'id=?',
      whereArgs: [id],
    );
  });

  Future<void> pause(String id, bool paused, DateTime now) =>
      db.transaction((tx) async {
        final r = (await tx.rawQuery('SELECT * FROM schedules WHERE id=?', [
          id,
        ])).single;
        int index = r['cursor'] as int;
        if (!paused) {
          while (dueFor(r, index).isBefore(dayOnly(now))) {
            index++;
          }
          await tx.delete(
            'occurrences',
            where: "schedule=? AND state='upcoming' AND due<?",
            whereArgs: [id, iso(now)],
          );
        }
        await tx.update(
          'schedules',
          {'paused': paused ? 1 : 0, 'cursor': index},
          where: 'id=?',
          whereArgs: [id],
        );
      });
  Future<void> remove(String id) async {
    await db.delete('schedules', where: 'id=?', whereArgs: [id]);
  }

  Future<void> change(RowData row, {int? amount, bool skip = false}) async {
    requireMoney(skip || (amount ?? 0) > 0, 'Enter a positive amount.');
    final count = await db.update(
      'occurrences',
      skip ? {'state': 'skipped'} : {'amount': amount},
      where:
          "schedule=? AND due=? AND state IN ('pending','blocked','upcoming')",
      whereArgs: [row['id'], row['due']],
    );
    requireMoney(
      count == 1,
      'This occurrence has changed. Refresh and try again.',
    );
  }

  // Never leave a transaction without its matching occurrence marker.
  Future<String> _post(
    DatabaseExecutor tx,
    RowData r,
    String date,
    int cents,
    Release? release,
  ) async {
    requireMoney(
      r['category'] != null,
      'This category was deleted. Edit the schedule to select another.',
    );
    final account = r['account'] as String;
    final a = Account.read(
      (await tx.rawQuery('SELECT * FROM account_balances WHERE id=?', [
        account,
      ])).single,
    );
    requireMoney(
      (await tx.rawQuery('SELECT 1 FROM archived_accounts WHERE id=?', [
        account,
      ])).isEmpty,
      'Restore this account first.',
    );
    if (r['type'] == 'expense')
      requireMoney(
        cents <= a.balance,
        'Insufficient funds. Transfer money to this account first.',
      );
    final ledgerId = const Uuid().v4();
    final now = DateTime.now(), due = DateTime.parse(date);
    final posted = now.copyWith(year: due.year, month: due.month, day: due.day);
    await tx.insert('transactions', {
      'id': ledgerId,
      'account_id': account,
      'title': r['title'],
      'amount': cents / 100,
      'category_id': r['category'],
      'type': r['type'],
      'method': r['method'],
      'notes': 'Recurring',
      'is_recurring': 1,
      'transaction_timestamp': posted.millisecondsSinceEpoch,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await resolveShortfall(tx, r['title'] as String, release);
    await tx.update(
      'occurrences',
      {'state': 'posted'},
      where: 'schedule=? AND due=?',
      whereArgs: [r['id'], date],
    );
    return ledgerId;
  }

  Future<void> confirm(RowData row, Release? release) =>
      db.transaction((tx) async {
        await confirmInTransaction(tx, row, release);
      });

  Future<String> confirmInTransaction(
    Transaction tx,
    RowData row,
    Release? release,
  ) async {
    final records = await tx.rawQuery(
      """SELECT s.*,o.amount actual FROM schedules s JOIN occurrences o ON s.id=o.schedule WHERE s.id=? AND o.due=? AND o.state IN ('pending','blocked') AND s.paused=0""",
      [row['id'], row['due']],
    );
    requireMoney(
      records.length == 1 &&
          records.single.entries.every(
            (e) => e.key == 'cursor' || row[e.key] == e.value,
          ),
      'This occurrence has changed. Refresh and try again.',
    );
    return _post(
      tx,
      records.single,
      row['due'] as String,
      row['actual'] as int,
      release,
    );
  }

  // Bound each write lock. The cursor is advanced in the same commit as each
  // batch, so foreground and background checks can safely overlap.
  Future<int> process(DateTime now) async {
    final today = iso(now);
    int posted = 0;
    for (final rule in await db.rawQuery(
      "SELECT id FROM schedules WHERE paused=0 ORDER BY type DESC,id",
    )) {
      bool more = true;
      while (more) {
        more = await db.transaction((tx) async {
          final rows = await tx.rawQuery(
            'SELECT * FROM schedules WHERE id=? AND paused=0',
            [rule['id']],
          );
          if (rows.isEmpty) return false;
          final r = rows.single, id = r['id'] as String;
          int index = r['cursor'] as int;
          for (int n = 0; n < 50; n++) {
            final date = iso(dueFor(r, index));
            final existing = await tx.rawQuery(
              'SELECT * FROM occurrences WHERE schedule=? AND due=?',
              [id, date],
            );
            if (existing.isNotEmpty && existing.single['state'] != 'upcoming') {
              index++;
              continue;
            }
            final cents =
                (existing.isEmpty ? r['amount'] : existing.single['amount'])
                    as int;
            if (existing.isEmpty)
              await tx.insert('occurrences', {
                'schedule': id,
                'due': date,
                'amount': cents,
                'state': 'upcoming',
              });
            if (date.compareTo(today) > 0) break;
            String state = 'pending';
            if (r['automatic'] == 1) {
              // Preflight before writing. A shortfall must never auto-release savings.
              final balance =
                  (await tx.rawQuery(
                        'SELECT balance-reserved free FROM account_balances WHERE id=?',
                        [r['account']],
                      )).single['free']
                      as int;
              final archived = (await tx.rawQuery(
                'SELECT 1 FROM archived_accounts WHERE id=?',
                [r['account']],
              )).isNotEmpty;
              if (r['category'] == null ||
                  archived ||
                  r['type'] == 'expense' && cents > balance) {
                state = 'blocked';
              } else {
                await _post(tx, r, date, cents, null);
                posted++;
                state = 'posted';
              }
            }
            if (state != 'posted')
              await tx.update(
                'occurrences',
                {'state': state},
                where: 'schedule=? AND due=?',
                whereArgs: [id, date],
              );
            index++;
          }
          if (index == r['cursor']) return false;
          await tx.update(
            'schedules',
            {'cursor': index},
            where: 'id=?',
            whereArgs: [id],
          );
          return true;
        });
      }
    }
    return posted;
  }

  Future<Map<String, int>> options() async => {
    for (final r in await db.rawQuery('SELECT * FROM alert_options'))
      r['key'] as String: r['value'] as int,
  };
  Future<void> setOption(String key, int value) async {
    await db.insert('alert_options', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
