import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'savings_store.dart';
import 'recurring_store.dart';
import '../Model/savings.dart';

Future<void> migrateSms(DatabaseExecutor db) async {
  for (final sql in smsSchema) {
    await db.execute(sql);
  }
}

const smsSchema = [
  '''CREATE TABLE IF NOT EXISTS sms_options(
    id INTEGER PRIMARY KEY CHECK(id=1), mode TEXT NOT NULL DEFAULT 'off',
    notes TEXT NOT NULL DEFAULT 'short')''',
  '''INSERT OR IGNORE INTO sms_options(id) VALUES(1)''',
  '''CREATE TABLE IF NOT EXISTS sms_links(
    sender TEXT NOT NULL, suffix TEXT NOT NULL, account TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    PRIMARY KEY(sender,suffix,account))''',
  '''CREATE TABLE IF NOT EXISTS sms_merchants(
    merchant TEXT PRIMARY KEY, title TEXT, category TEXT REFERENCES categories(id) ON DELETE SET NULL,
    review INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE IF NOT EXISTS sms_aliases(
    alias TEXT PRIMARY KEY, merchant TEXT NOT NULL REFERENCES sms_merchants(merchant) ON DELETE CASCADE)''',
  '''CREATE TABLE IF NOT EXISTS sms_entries(
    id TEXT PRIMARY KEY, sender TEXT NOT NULL, suffix TEXT NOT NULL, reference TEXT NOT NULL,
    merchant TEXT NOT NULL, title TEXT NOT NULL, cents INTEGER NOT NULL, currency TEXT NOT NULL,
    type TEXT NOT NULL, method TEXT NOT NULL, account TEXT REFERENCES accounts(id) ON DELETE SET NULL,
    category TEXT REFERENCES categories(id) ON DELETE SET NULL, notes TEXT NOT NULL,
    at INTEGER NOT NULL, received INTEGER NOT NULL, reason TEXT NOT NULL, state TEXT NOT NULL,
    ledger TEXT REFERENCES transactions(id) ON DELETE SET NULL)''',
  '''CREATE INDEX IF NOT EXISTS sms_history ON sms_entries(state,received DESC)''',
  '''CREATE INDEX IF NOT EXISTS sms_match ON sms_entries(cents,received)''',
  '''CREATE INDEX IF NOT EXISTS sms_ref ON sms_entries(reference,suffix)''',
];

class SmsStore {
  final Database db;
  SmsStore(this.db);

  Future<List<RowData>> matches(
    RowData row, {
    DatabaseExecutor? executor,
  }) async {
    if (row['account'] == null) return [];
    final tx = executor ?? db;
    final at = row['at'] as int;
    final day = DateTime.fromMillisecondsSinceEpoch(at);
    final from = DateTime(day.year, day.month, day.day - 1),
        until = DateTime(day.year, day.month, day.day + 2);
    final args = [row['account'], row['type'], row['cents']];
    final recorded = await tx.rawQuery(
      """SELECT id,title,transaction_timestamp,'ledger' kind FROM transactions
        WHERE account_id=? AND type=? AND ROUND(amount*100)=? AND transaction_timestamp>=? AND transaction_timestamp<? LIMIT 10""",
      [...args, from.millisecondsSinceEpoch, until.millisecondsSinceEpoch],
    );
    final due = await tx.rawQuery(
      """SELECT s.*,o.due,o.amount actual,'recurring' kind FROM schedules s JOIN occurrences o ON s.id=o.schedule
        WHERE s.account=? AND s.type=? AND o.amount=? AND s.paused=0 AND o.state IN ('pending','blocked') AND o.due>=? AND o.due<?""",
      [...args, iso(from), iso(until)],
    );
    final pairs = await tx.rawQuery(
      """SELECT id,account,title,'transfer' kind FROM sms_entries
        WHERE state='pending' AND account<>? AND type<>? AND cents=? AND currency=? AND ABS(received-?)<=86400000
        AND (reference='' OR ?='' OR reference=?) LIMIT 10""",
      [
        ...args,
        row['currency'],
        row['received'],
        row['reference'],
        row['reference'],
      ],
    );
    return [...recorded, ...due, ...pairs];
  }

  Future<void> reconcile(RowData row, RowData match, Release? release) =>
      db.transaction((tx) async {
        final fresh = await matches(row, executor: tx);
        requireMoney(
          fresh.any((m) => match.entries.every((e) => m[e.key] == e.value)),
          'This match changed. Reopen the entry.',
        );
        String? key;
        final transfer = match['kind'] == 'transfer';
        if (transfer) {
          final source = row['type'] == 'expense' ? row : match;
          final destination = row['type'] == 'expense' ? match : row;
          await SavingsStore(db).transferInTransaction(
            tx,
            source['account'] as String,
            destination['account'] as String,
            row['cents'] as int,
            row['at'] as int,
          );
        } else if (match['kind'] == 'recurring') {
          key = await RecurringStore(
            db,
          ).confirmInTransaction(tx, match, release);
        } else {
          key = match['id'] as String;
        }
        for (final id in [row['id'], if (transfer) match['id']]) {
          requireMoney(
            await tx.update(
                  'sms_entries',
                  {
                    'state': transfer ? 'transfer' : 'approved',
                    'ledger': key,
                    'notes': '',
                  },
                  where: "id=? AND state='pending'",
                  whereArgs: [id],
                ) ==
                1,
            'This entry was already handled.',
          );
        }
      });

  Future<void> option(String key, String value) async {
    await db.update('sms_options', {key: value}, where: 'id=1');
  }

  Future<void> link(String sender, String suffix, String account) async {
    final name = sender.trim().toUpperCase();
    requireMoney(
      RegExp(r'^[A-Z0-9+.-]{3,24}$').hasMatch(name) &&
          RegExp(r'^\d{4}$').hasMatch(suffix),
      'Enter the exact SMS sender and last four digits.',
    );
    await db.insert('sms_links', {
      'sender': name,
      'suffix': suffix,
      'account': account,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> mapMerchant(
    String merchant,
    String title,
    String? category,
    bool review,
    String aliases,
  ) => db.transaction((tx) async {
    await tx.update(
      'sms_merchants',
      {
        'title': title.trim().isEmpty ? null : title.trim(),
        'category': category,
        'review': review ? 1 : 0,
      },
      where: 'merchant=?',
      whereArgs: [merchant],
    );
    await tx.delete('sms_aliases', where: 'merchant=?', whereArgs: [merchant]);
    for (final alias
        in aliases.toUpperCase().split(',').map((s) => s.trim()).toSet()) {
      if (alias.isEmpty || alias == merchant) continue;
      requireMoney(
        (await tx.rawQuery('SELECT 1 FROM sms_aliases WHERE alias=?', [
          alias,
        ])).isEmpty,
        'Alias already in use.',
      );
      await tx.insert('sms_aliases', {'alias': alias, 'merchant': merchant});
    }
  });

  Future<void> reject(String id) async {
    await db.update(
      'sms_entries',
      {'state': 'rejected', 'notes': ''},
      where: "id=? AND state='pending'",
      whereArgs: [id],
    );
  }

  Future<void> approve(
    String id,
    RowData values,
    Release? release,
  ) => db.transaction((tx) async {
    final account = values['account_id'];
    final cents = ((values['amount'] as num) * 100).round();
    final balances = await tx.rawQuery(
      'SELECT balance FROM account_balances WHERE id=? AND id NOT IN (SELECT id FROM archived_accounts)',
      [account],
    );
    requireMoney(
      balances.length == 1 &&
          cents > 0 &&
          (values['type'] == 'income' ||
              (balances.single['balance'] as int) >= cents),
      'Check the account and available funds.',
    );
    final key = const Uuid().v4();
    await tx.insert('transactions', {
      ...values,
      'id': key,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await resolveShortfall(tx, values['title'] as String, release);
    final changed = await tx.update(
      'sms_entries',
      {'state': 'approved', 'ledger': key, 'notes': ''},
      where: "id=? AND state='pending'",
      whereArgs: [id],
    );
    requireMoney(changed == 1, 'This entry was already handled.');
  });
}
