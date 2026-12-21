import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../Model/loan.dart';
import '../Model/savings.dart';
import 'savings_store.dart';

const loanCategories = {
  'lent': 'Money lent',
  'borrowed': 'Money borrowed',
  'received': 'Repayment received',
  'repaid': 'Repayment sent',
};
const loanSchema = [
  """CREATE TABLE loan_people(id TEXT PRIMARY KEY,name TEXT NOT NULL,phone TEXT,upi TEXT COLLATE NOCASE UNIQUE,photo TEXT,bank INTEGER NOT NULL DEFAULT 0)""",
  """CREATE TABLE loans(id TEXT PRIMARY KEY REFERENCES transactions(id) ON DELETE CASCADE,
    person TEXT NOT NULL REFERENCES loan_people(id),rate TEXT NOT NULL,fee INTEGER NOT NULL,
    due INTEGER,remind INTEGER NOT NULL,cadence TEXT NOT NULL,archived INTEGER NOT NULL DEFAULT 0,written INTEGER)""",
  """CREATE TABLE loan_payments(id TEXT PRIMARY KEY REFERENCES transactions(id) ON DELETE CASCADE,
    loan TEXT NOT NULL REFERENCES loans(id) ON DELETE RESTRICT,interest INTEGER NOT NULL DEFAULT 0)""",
  """CREATE INDEX loan_history ON loan_payments(loan)""",
  """CREATE VIEW loan_movements AS SELECT t.*,CASE WHEN l.id IS NOT NULL THEN 0.0
    WHEN p.id IS NOT NULL THEN p.interest/100.0 ELSE t.amount END operating,
    COALESCE(l.id,p.loan) agreement,p.interest charge
    FROM transactions t LEFT JOIN loans l ON l.id=t.id LEFT JOIN loan_payments p ON p.id=t.id""",
  """CREATE VIEW operating_transactions AS SELECT id,title,category_id,notes,operating amount,type,method,transaction_timestamp,created_at,account_id,is_recurring FROM loan_movements WHERE agreement IS NULL OR operating>0""",
];

Future<void> migrateLoans(DatabaseExecutor tx) async {
  for (final sql in loanSchema) {
    await tx.execute(sql);
  }
  for (final entry in loanCategories.entries) {
    await tx.rawInsert(
      'INSERT OR IGNORE INTO categories(id,name) VALUES(?,?)',
      ['loan-${entry.key}', entry.value],
    );
  }
}

class LoanStore {
  final Database db;
  LoanStore(this.db);
  Future<List<RowData>> people() =>
      db.query('loan_people', orderBy: 'name COLLATE NOCASE');
  Future<String> savePerson(String? id, RowData fields) async {
    final key = id ?? const Uuid().v4();
    requireMoney((fields['name'] as String).trim().isNotEmpty, 'Enter a name.');
    final upi = (fields['upi'] as String?)?.trim().toUpperCase() ?? '';
    requireMoney(
      upi.isEmpty || RegExp(r'^[A-Z0-9._-]+@[A-Z0-9-]+$').hasMatch(upi),
      'Check the UPI ID.',
    );
    final values = {...fields, 'upi': upi.isEmpty ? null : upi};
    try {
      if (id == null) {
        await db.insert('loan_people', {'id': key, ...values});
      } else {
        await db.update('loan_people', values, where: 'id=?', whereArgs: [key]);
      }
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError())
        throw const MoneyError('This UPI ID is already linked.');
      rethrow;
    }
    return key;
  }

  static Future<List<Loan>> read(DatabaseExecutor tx, {String? id}) async {
    final args = [if (id != null) id];
    final rows = await tx.rawQuery(
      """SELECT t.*,l.person,l.rate,l.fee,l.due,l.remind,l.cadence,l.archived,l.written,u.name,u.upi,u.phone,u.photo,u.bank
      FROM loans l JOIN transactions t ON t.id=l.id JOIN loan_people u ON u.id=l.person
      ${id == null ? '' : 'WHERE l.id=?'} ORDER BY t.transaction_timestamp DESC""",
      args,
    );
    final paid = await tx.rawQuery(
      """SELECT t.*,p.loan,p.interest FROM loan_payments p JOIN transactions t ON t.id=p.id
      ${id == null ? '' : 'WHERE p.loan=?'} ORDER BY t.transaction_timestamp,t.created_at,t.id""",
      args,
    );
    final groups = <String, List<RowData>>{};
    for (final p in paid) {
      (groups[p['loan'] as String] ??= []).add(p);
    }
    return [for (final row in rows) Loan(row, groups[row['id']] ?? [])];
  }

  Future<List<Loan>> all() => db.transaction((tx) => read(tx));
  static Future<String?> linked(DatabaseExecutor tx, String id) async {
    final rows = await tx.rawQuery(
      'SELECT id FROM loans WHERE id=? UNION ALL SELECT loan FROM loan_payments WHERE id=?',
      [id, id],
    );
    return rows.firstOrNull?['id'] as String?;
  }

  static Future<void> sync(DatabaseExecutor tx, String id) async {
    final item = (await read(tx, id: id)).single;
    for (final p in item.movements) {
      final interest = item.charges[p['id']];
      if (interest != p['interest']) {
        await tx.update(
          'loan_payments',
          {'interest': interest},
          where: 'id=?',
          whereArgs: [p['id']],
        );
      }
    }
  }

  Future<void> save({
    required RowData transaction,
    required RowData terms,
    String? parent,
    bool advance = false,
    String? existing,
    String? sms,
    bool editing = false,
    Release? release,
  }) => db.transaction((tx) async {
    final id = existing ?? const Uuid().v4();
    final root = parent ?? id;
    final before = await linked(tx, id);
    requireMoney(
      editing ? before == root : before == null,
      'This transaction has already changed.',
    );
    final incoming = transaction['type'] == 'income';
    if (parent == null && !incoming) {
      requireMoney(
        (await tx.query(
          'loan_people',
          where: 'id=? AND bank=1',
          whereArgs: [terms['person']],
        )).isEmpty,
        'Choose a person when lending.',
      );
    }
    final cents = loanCents(transaction);
    requireMoney(cents > 0, 'Enter a positive amount.');
    final at = transaction['transaction_timestamp'] as int;
    final now = DateTime.now().millisecondsSinceEpoch;
    requireMoney(at <= now + 60000, 'Use a date and time up to now.');
    final checkBalances = <Object?>{
      if (!incoming && existing == null) transaction['account_id'],
    };
    if (existing != null) {
      final original = (await tx.query(
        'transactions',
        where: 'id=?',
        whereArgs: [id],
      )).single;
      requireMoney(
        original['type'] == transaction['type'] &&
            original['is_recurring'] != 1,
        'Cannot convert a scheduled entry or change its direction.',
      );
      if (editing) {
        final changedAccount =
            original['account_id'] != transaction['account_id'];
        if (incoming && (changedAccount || cents < loanCents(original)))
          checkBalances.add(original['account_id']);
        if (!incoming && (changedAccount || cents > loanCents(original)))
          checkBalances.add(transaction['account_id']);
      }
      if (!editing)
        requireMoney(
          loanCents(original) == cents &&
              original['account_id'] == transaction['account_id'] &&
              original['transaction_timestamp'] == at,
          'Transaction changed. Reopen it.',
        );
    }
    if (parent != null || editing) {
      final agreement = (await read(tx, id: root)).single;
      requireMoney(
        !agreement.writtenOff && !agreement.archived,
        'Restore this agreement before editing.',
      );
      if (parent != null) {
        requireMoney(
          incoming == (advance ? !agreement.lent : agreement.lent),
          'Check payment direction.',
        );
      } else if (agreement.movements.isNotEmpty) {
        requireMoney(
          agreement.person == terms['person'],
          'Cannot move repayment history to another person.',
        );
      }
    }
    final account = transaction['account_id'];
    requireMoney(
      account != null &&
          (await tx.query(
            'archived_accounts',
            where: 'id=?',
            whereArgs: [account],
          )).isEmpty,
      'Choose an active account.',
    );
    final kind = parent == null || advance
        ? (incoming ? 'borrowed' : 'lent')
        : (incoming ? 'received' : 'repaid');
    final cat = loanCategories[kind]!;
    final category = (await tx.query(
      'categories',
      where: 'name=?',
      whereArgs: [cat],
    )).firstOrNull;
    requireMoney(category != null, 'Restore the $cat category first.');
    final fields = {...transaction, 'category_id': category!['id']};
    if (existing == null) {
      await tx.insert('transactions', {'id': id, ...fields, 'created_at': now});
    } else {
      await tx.update('transactions', fields, where: 'id=?', whereArgs: [id]);
    }
    if (parent == null) {
      if (editing) {
        await tx.update('loans', terms, where: 'id=?', whereArgs: [id]);
      } else {
        await tx.insert('loans', {'id': id, ...terms});
      }
    } else if (!editing) {
      await tx.insert('loan_payments', {'id': id, 'loan': parent});
    }
    await sync(tx, root);
    if (sms != null) {
      requireMoney(
        await tx.update(
              'sms_entries',
              {'ledger': id, 'state': 'approved', 'notes': ''},
              where: "state='pending' AND id=?",
              whereArgs: [sms],
            ) ==
            1,
        'This SMS was already handled.',
      );
    }
    for (final affected in checkBalances) {
      final bal = (await tx.query(
        'account_balances',
        where: 'id=?',
        whereArgs: [affected],
      )).single;
      requireMoney(
        (bal['balance'] as int) >= 0,
        'Insufficient funds in this account.',
      );
    }
    await resolveShortfall(tx, transaction['title'] as String, release);
  });

  static Future<void> remove(DatabaseExecutor tx, String id) async {
    final root = await linked(tx, id);
    if (root != null) {
      final loan = (await read(tx, id: root)).single;
      requireMoney(
        !loan.archived && !loan.writtenOff,
        'Restore this agreement first.',
      );
      requireMoney(
        id != root || loan.movements.isEmpty,
        'Remove the linked entries before deleting this loan.',
      );
    }
    await tx.delete('transactions', where: 'id=?', whereArgs: [id]);
    if (root != null && root != id) await sync(tx, root);
  }

  Future<void> status(
    String id, {
    bool? archive,
    bool? writeOff,
  }) => db.transaction((tx) async {
    final loan = (await read(tx, id: id)).single;
    if (archive == true)
      requireMoney(loan.remaining == 0, 'Only closed loans can be archived.');
    await tx.update(
      'loans',
      {
        if (archive != null) 'archived': archive ? 1 : 0,
        if (writeOff != null)
          'written': writeOff ? DateTime.now().millisecondsSinceEpoch : null,
      },
      where: 'id=?',
      whereArgs: [id],
    );
  });
}
