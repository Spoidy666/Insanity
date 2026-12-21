import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../Model/savings.dart';

const cashId = 'default-cash', bankId = 'default-bank';
String defaultAccount(String method) => method == 'cash' ? cashId : bankId;

class MoneyError implements Exception {
  final String message;
  const MoneyError(this.message);
  @override
  String toString() => message;
}

void requireMoney(bool ok, String message) {
  if (!ok) throw MoneyError(message);
}

// New monetary values are stored as hundredths. Existing transaction amounts
// stay untouched, including their original payment method.
Future<void> migrateAccounts(DatabaseExecutor db) async {
  await db.execute(
    """CREATE TABLE IF NOT EXISTS accounts(
 id TEXT PRIMARY KEY,name TEXT NOT NULL COLLATE NOCASE UNIQUE,kind TEXT NOT NULL,icon TEXT NOT NULL,opening INTEGER NOT NULL DEFAULT 0)""",
  );
  for (final a in [
    [cashId, 'Cash', 'cash'],
    [bankId, 'Unassigned bank', 'bank'],
  ]) {
    await db.rawInsert(
      'INSERT OR IGNORE INTO accounts(id,name,kind,icon) VALUES(?,?,?,?)',
      [...a, a.last],
    );
  }
  final cols = await db.rawQuery('PRAGMA table_info(transactions)');
  if (!cols.any((c) => c['name'] == 'account_id')) {
    await db.execute(
      'ALTER TABLE transactions ADD COLUMN account_id TEXT REFERENCES accounts(id)',
    );
  }
  await db.execute(
    "UPDATE transactions SET account_id=CASE WHEN method='cash' THEN 'default-cash' ELSE 'default-bank' END WHERE account_id IS NULL",
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS ledger_account_date ON transactions(account_id,transaction_timestamp DESC,id DESC)',
  );
  await db.execute(
    """CREATE TABLE IF NOT EXISTS transfers(
 id TEXT PRIMARY KEY,source TEXT NOT NULL REFERENCES accounts(id),destination TEXT NOT NULL REFERENCES accounts(id),
 amount INTEGER NOT NULL CHECK(amount>0),at INTEGER NOT NULL,CHECK(source<>destination))""",
  );
  for (final col in ['source', 'destination']) {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS transfers_${col}_date ON transfers($col,at DESC,id DESC)',
    );
  }
  await db.execute(
    """CREATE TABLE IF NOT EXISTS savings_goals(
 id TEXT PRIMARY KEY,name TEXT NOT NULL,icon TEXT NOT NULL,target INTEGER CHECK(target>0),installment INTEGER CHECK(installment>0),
 start TEXT NOT NULL,deadline TEXT,frequency TEXT NOT NULL,status TEXT NOT NULL, CHECK(deadline IS NULL OR (target IS NOT NULL AND installment IS NULL)))""",
  );
  await db.execute(
    """CREATE TABLE IF NOT EXISTS savings_entries(
 id INTEGER PRIMARY KEY AUTOINCREMENT,goal TEXT NOT NULL REFERENCES savings_goals(id),account TEXT NOT NULL REFERENCES accounts(id),
 amount INTEGER NOT NULL CHECK(amount<>0),at INTEGER NOT NULL,note TEXT NOT NULL,initial INTEGER NOT NULL DEFAULT 0)""",
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS savings_by_goal ON savings_entries(goal,at DESC,id DESC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS savings_by_account ON savings_entries(account,goal)',
  );
  await db.execute(
    """CREATE VIEW IF NOT EXISTS account_balances AS SELECT a.*,
 a.opening + CAST(ROUND(COALESCE((SELECT SUM(CASE type WHEN 'income' THEN amount ELSE -amount END) FROM transactions WHERE account_id=a.id),0)*100) AS INTEGER)
 + COALESCE((SELECT SUM(amount) FROM transfers WHERE destination=a.id),0)
 - COALESCE((SELECT SUM(amount) FROM transfers WHERE source=a.id),0) AS balance,
 COALESCE((SELECT SUM(amount) FROM savings_entries WHERE account=a.id),0) AS reserved FROM accounts a""",
  );
}

Future<void> _checkArchived(DatabaseExecutor tx) async {
  requireMoney(
    (await tx.rawQuery(
      'SELECT 1 FROM archived_accounts x JOIN account_balances b ON b.id=x.id WHERE b.balance<>0 OR b.reserved<>0 LIMIT 1',
    )).isEmpty,
    'Restore the archived account before changing its balance.',
  );
}

Future<void> checkReserves(DatabaseExecutor tx) async {
  await _checkArchived(tx);
  // Most existing ledgers have no savings. Avoid scanning their balances.
  if ((await tx.rawQuery('SELECT 1 FROM savings_entries LIMIT 1')).isEmpty)
    return;
  final bad = await tx.rawQuery(
    """SELECT name FROM account_balances WHERE reserved>0 AND balance<reserved LIMIT 1""",
  );
  if (bad.isNotEmpty)
    throw MoneyError(
      'Release savings from ${bad.first['name']} or transfer funds there first.',
    );
}

Future<void> migrateArchive(DatabaseExecutor db) => db.execute(
  'CREATE TABLE IF NOT EXISTS archived_accounts(id TEXT PRIMARY KEY REFERENCES accounts(id))',
);

class ReleaseRequest extends MoneyError {
  final String account, name;
  final int needed;
  final Map<String, ({String name, int held})> goals;
  const ReleaseRequest(this.account, this.name, this.needed, this.goals)
    : super('Choose savings to release.');
  void validate(Map<String, int> parts) {
    requireMoney(
      parts.isNotEmpty &&
          parts.entries.every(
            (e) => e.value > 0 && e.value <= (goals[e.key]?.held ?? 0),
          ) &&
          parts.values.fold<int>(0, (n, v) => n + v) == needed,
      'Choose exactly the shortfall from eligible goals.',
    );
  }
}

typedef Release = ({String account, Map<String, int> parts});

/// Called after the proposed ledger write, inside its transaction. Throwing
/// rolls back the entire attempt before the UI asks for a decision.
Future<void> resolveShortfall(
  DatabaseExecutor tx,
  String title,
  Release? release,
) async {
  await _checkArchived(tx);
  final rows = await tx.rawQuery(
    'SELECT * FROM account_balances WHERE reserved>0 AND balance<reserved',
  );
  if (rows.isEmpty) {
    requireMoney(release == null, 'Balances changed. Please try again.');
    return;
  }
  requireMoney(
    rows.length == 1,
    'Transfer funds to the affected accounts first.',
  );
  final a = Account.read(rows.single);
  requireMoney(
    a.balance >= 0,
    'Insufficient funds in ${a.name}. Transfer money there first.',
  );
  final sources = await tx.rawQuery(
    "SELECT g.id,g.name,SUM(e.amount) held FROM savings_entries e JOIN savings_goals g ON g.id=e.goal WHERE e.account=? AND g.status!='archived' GROUP BY g.id HAVING SUM(e.amount)>0 ORDER BY g.name",
    [a.id],
  );
  final request = ReleaseRequest(a.id, a.name, -a.available, {
    for (final r in sources)
      r['id'] as String: (name: r['name'] as String, held: r['held'] as int),
  });
  requireMoney(
    request.goals.values.fold<int>(0, (n, g) => n + g.held) >= request.needed,
    'Restore archived savings or transfer funds into ${a.name} first.',
  );
  if (release == null) throw request;
  requireMoney(release.account == a.id, 'Account changed. Please try again.');
  request.validate(release.parts);
  for (final e in release.parts.entries) {
    await tx.insert('savings_entries', {
      'account': a.id,
      'goal': e.key,
      'amount': -e.value,
      'at': DateTime.now().millisecondsSinceEpoch,
      'note': 'Released for $title',
    });
  }
  await checkReserves(tx);
}

class SavingsStore {
  Future<void> deleteGoal(String id) => db.transaction((tx) async {
    await tx.delete('savings_entries', where: 'goal=?', whereArgs: [id]);
    requireMoney(
      await tx.delete('savings_goals', where: 'id=?', whereArgs: [id]) == 1,
      'Goal unavailable.',
    );
  });
  Future<void> archiveAccount(String id, bool archive) =>
      db.transaction((tx) async {
        if (!archive) {
          await tx.delete('archived_accounts', where: 'id=?', whereArgs: [id]);
          return;
        }
        requireMoney(
          id != cashId && id != bankId,
          'Default accounts must stay active.',
        );
        final a = (await accounts(tx)).firstWhere((a) => a.id == id);
        requireMoney(
          a.balance == 0 && a.reserved == 0,
          'Move the remaining funds and release savings before archiving.',
        );
        await tx.insert('archived_accounts', {'id': id});
      });

  final Database db;
  SavingsStore(this.db);
  Future<List<Account>> accounts([
    DatabaseExecutor? tx,
  ]) async => (await (tx ?? db).rawQuery(
    'SELECT b.*,EXISTS(SELECT 1 FROM archived_accounts x WHERE x.id=b.id) archived FROM account_balances b ORDER BY name',
  )).map(Account.read).toList();
  Future<Overview> overview() => db.transaction((tx) async {
    final today = dayOnly(DateTime.now());
    final accountsList = await accounts(tx);
    final goals = (await tx.rawQuery(
      """SELECT g.*,COALESCE(SUM(e.amount),0) saved FROM savings_goals g LEFT JOIN savings_entries e ON e.goal=g.id GROUP BY g.id ORDER BY g.rowid DESC""",
    )).map(Goal.read).toList();
    final allocations = <String, int>{}, periods = <String, int>{};
    for (final r in await tx.rawQuery(
      'SELECT goal,account,SUM(amount) amount FROM savings_entries GROUP BY account,goal',
    )) {
      allocations["${r['goal']}/${r['account']}"] = r['amount'] as int;
    }
    final batch = tx.batch();
    for (final g in goals) {
      batch.rawQuery(
        'SELECT COALESCE(SUM(amount),0) n FROM savings_entries WHERE goal=? AND at>=? AND initial=0',
        [g.id, g.boundary(g.period(today)).millisecondsSinceEpoch],
      );
    }
    final values = await batch.commit();
    for (final (i, g) in goals.indexed) {
      periods[g.id] = (values[i] as List).single['n'] as int;
    }
    return Overview(accountsList, goals, allocations, periods, today);
  });
  Future<void> addAccount(
    String name,
    AccountKind kind,
    String icon,
    int opening, {
    String? id,
  }) async {
    requireMoney(
      name.trim().isNotEmpty && opening >= 0,
      'Enter a name and a valid opening balance.',
    );
    try {
      final fields = {
        'name': name.trim(),
        'kind': kind.name,
        'icon': icon,
        'opening': opening,
      };
      if (id == null) {
        await db.insert('accounts', {'id': const Uuid().v4(), ...fields});
      } else {
        await db.transaction((tx) async {
          requireMoney(
            await tx.update(
                  'accounts',
                  fields,
                  where:
                      'id=? AND id NOT IN (SELECT id FROM archived_accounts)',
                  whereArgs: [id],
                ) ==
                1,
            'Restore this account first.',
          );
          await checkReserves(tx);
        });
      }
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError())
        throw const MoneyError('This account name is already in use.');
      rethrow;
    }
  }

  Future<void> transfer(String from, String to, int amount) => db.transaction(
    (tx) => transferInTransaction(
      tx,
      from,
      to,
      amount,
      DateTime.now().millisecondsSinceEpoch,
    ),
  );

  Future<void> transferInTransaction(
    Transaction tx,
    String from,
    String to,
    int amount,
    int at,
  ) async {
    requireMoney(
      from != to && amount > 0,
      'Choose two different accounts and a positive amount.',
    );
    final list = await accounts(tx);
    final a = list.firstWhere((a) => a.id == from);
    requireMoney(
      !a.archived &&
          amount <= a.available &&
          !list.firstWhere((v) => v.id == to).archived,
      'The source account has insufficient available funds.',
    );
    await tx.insert('transfers', {
      'id': const Uuid().v4(),
      'source': from,
      'destination': to,
      'amount': amount,
      'at': at,
    });
  }

  Future<void> saveGoal(
    Goal g, {
    bool create = false,
    int initial = 0,
    String? account,
  }) => db.transaction((tx) async {
    requireMoney(g.name.trim().isNotEmpty, 'Enter a savings name.');
    requireMoney(
      initial >= 0 && (g.target ?? 1) > 0 && (g.installment ?? 1) > 0,
      'Check your amounts.',
    );
    requireMoney(
      g.deadline == null ||
          (g.target != null &&
              g.installment == null &&
              !g.deadline!.isBefore(g.start)),
      'Check the deadline and target.',
    );
    if (create) {
      await tx.insert('savings_goals', {'id': g.id, ...g.fields});
      if (initial > 0) {
        requireMoney(account != null, 'Choose an account.');
        await tx.insert('savings_entries', {
          'goal': g.id,
          'account': account,
          'amount': initial,
          'at': DateTime.now().millisecondsSinceEpoch,
          'note': 'Initial savings',
          'initial': 1,
        });
        await checkReserves(tx);
      }
    } else {
      requireMoney(
        await tx.update(
              'savings_goals',
              g.fields,
              where: 'id=?',
              whereArgs: [g.id],
            ) ==
            1,
        'Goal unavailable.',
      );
    }
  });
  Future<void> status(String goal, GoalStatus next) async {
    await db.update(
      'savings_goals',
      {'status': next.name},
      where: 'id=?',
      whereArgs: [goal],
    );
  }

  Future<void> record(
    String goal,
    String account,
    int amount,
    String note, {
    int? edit,
    bool remove = false,
  }) => db.transaction((tx) async {
    requireMoney(amount != 0, 'Enter a positive amount.');
    final status = (await tx.rawQuery(
      'SELECT status FROM savings_goals WHERE id=?',
      [goal],
    )).single['status'];
    requireMoney(status != 'archived', 'Restore this goal before editing it.');
    requireMoney(
      edit != null || amount < 0 || status == 'active',
      'Resume this goal before contributing.',
    );
    final values = {'amount': amount, 'note': note.trim(), 'account': account};
    if (edit == null) {
      requireMoney(!remove, 'Choose an entry.');
      await tx.insert('savings_entries', {
        ...values,
        'goal': goal,
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } else {
      final args = [edit, goal];
      const where = 'id=? AND goal=?';
      final changed = remove
          ? await tx.delete('savings_entries', where: where, whereArgs: args)
          : await tx.update(
              'savings_entries',
              values,
              where: where,
              whereArgs: args,
            );
      requireMoney(changed == 1, 'Entry unavailable.');
    }
    const insufficient =
        'This would withdraw more than this goal held in that account.';
    if (edit == null) {
      if (amount < 0) {
        final balance =
            (await tx.rawQuery(
                  'SELECT SUM(amount) n FROM savings_entries WHERE goal=? AND account=?',
                  [goal, account],
                )).single['n']
                as int;
        requireMoney(balance >= 0, insufficient);
      }
    } else {
      // An earlier edit must also leave every subsequent withdrawal covered.
      final balances = <String, int>{};
      RowData? cursor;
      while (true) {
        final rows = await tx.rawQuery(
          "SELECT id,at,account,amount FROM savings_entries WHERE goal=? ${cursor == null ? '' : 'AND (at>? OR (at=? AND id>?))'} ORDER BY at,id LIMIT 250",
          [
            goal,
            if (cursor != null) ...[cursor['at'], cursor['at'], cursor['id']],
          ],
        );
        for (final row in rows) {
          final key = row['account'] as String;
          final next = (balances[key] ?? 0) + (row['amount'] as int);
          requireMoney(next >= 0, insufficient);
          balances[key] = next;
        }
        if (rows.length < 250) break;
        cursor = rows.last;
      }
    }
    await checkReserves(tx);
  });

  Future<List<RowData>> history(
    String id, {
    required bool goal,
    RowData? after,
  }) async {
    final args = <Object?>[id];
    if (goal) {
      return db.rawQuery(
        """SELECT e.*,a.name label FROM savings_entries e JOIN accounts a ON e.account=a.id WHERE goal=? ${after == null ? '' : 'AND (at<? OR (at=? AND e.id<?))'} ORDER BY at DESC,e.id DESC LIMIT 26""",
        [
          ...args,
          if (after != null) ...[after['at'], after['at'], after['id']],
        ],
      );
    }
    return db.rawQuery(
      """SELECT * FROM (
 SELECT 't'||id id,transaction_timestamp at,title label,method note,CAST(ROUND(amount*100) AS INTEGER)*CASE type WHEN 'income' THEN 1 ELSE -1 END amount FROM transactions WHERE account_id=?
 UNION ALL SELECT 'x'||t.id,t.at,'To '||a.name,'Transfer',-t.amount FROM transfers t JOIN accounts a ON a.id=t.destination WHERE source=?
 UNION ALL SELECT 'x'||t.id,t.at,'From '||a.name,'Transfer',t.amount FROM transfers t JOIN accounts a ON a.id=t.source WHERE destination=?
 ) ${after == null ? '' : 'WHERE at<? OR (at=? AND id<?)'} ORDER BY at DESC,id DESC LIMIT 26""",
      [
        id,
        id,
        id,
        if (after != null) ...[after['at'], after['at'], after['id']],
      ],
    );
  }

  Future<List<int>> trend(String goal, int saved) async {
    final rows = await db.rawQuery(
      "SELECT SUM(amount) delta FROM savings_entries WHERE goal=? GROUP BY date(at/1000,'unixepoch','localtime') ORDER BY date(at/1000,'unixepoch','localtime') DESC LIMIT 30",
      [goal],
    );
    final result = [saved];
    for (final r in rows) {
      result.add(result.last - (r['delta'] as int));
    }
    return result.reversed.toList();
  }
}
