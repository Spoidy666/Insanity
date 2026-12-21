import 'recurring_store.dart';
import 'loan_store.dart';
import 'sms_store.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import 'savings_store.dart';
export 'savings_store.dart' show defaultAccount, MoneyError;

Map<String, String> accountNames = const {
  'default-cash': 'Cash',
  'default-bank': 'Unassigned bank',
};
Map<String, String> activeAccounts = accountNames;
double openingTotal = 0;
Future<void> refreshAccounts() async {
  final rows = await _db.rawQuery(
    'SELECT a.*,EXISTS(SELECT 1 FROM archived_accounts x WHERE x.id=a.id) archived FROM accounts a ORDER BY name',
  );
  activeAccounts = {
    for (final r in rows)
      if (r['archived'] == 0) r['id'] as String: r['name'] as String,
  };
  accountNames = {for (final r in rows) r['id'] as String: r['name'] as String};
  openingTotal = rows.fold<int>(0, (v, r) => v + (r['opening'] as int)) / 100;
}

Future<void> _checked(Future<void> Function(Transaction) write) =>
    _db.transaction((tx) async {
      await write(tx);
      await checkReserves(tx);
    });
late Database _db;
Database get ledgerDatabase => _db;
Future<List<Map<String, Object?>>>? _categories;
void invalidateCategories() => _categories = null;

Future<void> initializeDatabase({bool background = false}) async {
  final dbPath = await getDatabasesPath();
  final path = join(dbPath, 'transaction.db');

  _db = await openDatabase(
    path,
    version: 13,
    singleInstance: !background,
    onConfigure: (db) async {
      await db.rawQuery('PRAGMA busy_timeout=5000');
      await db.execute('PRAGMA foreign_keys = ON');
    },
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE categories (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL UNIQUE,
          icon_key TEXT
        );
      ''');

      await db.execute('''
        CREATE TABLE transactions (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          category_id TEXT NOT NULL,
          notes TEXT,
          is_recurring INTEGER NOT NULL DEFAULT 0,
          amount REAL NOT NULL CHECK (amount >= 0),
          type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
          method TEXT NOT NULL CHECK (method IN ('upi', 'cash', 'card')),
          transaction_timestamp INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          FOREIGN KEY (category_id) REFERENCES categories(id)
            ON DELETE CASCADE
            ON UPDATE CASCADE
        );
      ''');

      await _createIndexes(db);
      await _insertDefaultCategories(db);
      await migrateAccounts(db);
      await migrateArchive(db);
      await migrateRecurring(db);
      await migrateSms(db);
      await migrateLoans(db);
    },

    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 3) {
        await db.execute('''
          CREATE TABLE transactions_new (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            category_id TEXT NOT NULL,
            notes TEXT,
            amount REAL NOT NULL CHECK (amount >= 0),
            type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
            method TEXT NOT NULL CHECK (method IN ('upi', 'cash', 'card')),
            transaction_timestamp INTEGER NOT NULL,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (category_id) REFERENCES categories(id)
              ON DELETE CASCADE
              ON UPDATE CASCADE
          );
        ''');

        await db.execute('''
          INSERT INTO transactions_new (
            id, title, category_id, notes, amount,
            type, method, transaction_timestamp, created_at
          )
          SELECT 
            id, title, category_id, notes, amount,
            type, method, transaction_timestamp, created_at
          FROM transactions;
        ''');

        await db.execute('DROP TABLE transactions;');
        await db.execute(
          'ALTER TABLE transactions_new RENAME TO transactions;',
        );
      }
      if (oldVersion < 4) await _createIndexes(db);
      if (oldVersion < 5) await migrateCategoryIcons(db);
      if (oldVersion < 6) await migrateAccounts(db);
      if (oldVersion < 9) {
        await migrateArchive(db);
        await migrateRecurring(db);
      }
      if (oldVersion == 12)
        await db.execute(
          "ALTER TABLE loan_people ADD COLUMN bank INTEGER NOT NULL DEFAULT 0",
        );
      if (oldVersion < 12) await migrateSms(db);
      if (oldVersion < 11) {
        await db.execute(
          'ALTER TABLE transactions ADD COLUMN is_recurring INTEGER NOT NULL DEFAULT 0',
        );
        await db.execute(
          "UPDATE transactions SET is_recurring=1 WHERE notes='Recurring'",
        );
      }
      if (oldVersion < 12) {
        await migrateLoans(db);
        // Only repair date-only rows on their original local day. A linked
        // existing payment may predate its alert, so exclude earlier records.
        await db.execute(
          """UPDATE transactions SET transaction_timestamp=(
          SELECT received FROM sms_entries WHERE ledger=transactions.id)
          WHERE is_recurring=0 AND time(transaction_timestamp/1000,'unixepoch','localtime')='00:00:00'
          AND (SELECT count(*) FROM sms_entries WHERE ledger=transactions.id)=1
          AND EXISTS(SELECT 1 FROM sms_entries e WHERE e.ledger=transactions.id AND e.at=transactions.transaction_timestamp
             AND e.received<=transactions.created_at AND e.state IN ('approved','automatic')
             AND date(e.received/1000,'unixepoch','localtime')=date(e.at/1000,'unixepoch','localtime'))""",
        );
        await db.execute(
          """UPDATE sms_entries SET at=received WHERE state='pending'""",
        );
        await db.execute(
          """UPDATE transactions SET transaction_timestamp=created_at
          WHERE is_recurring=0 AND transaction_timestamp%1000=0 AND time(transaction_timestamp/1000,'unixepoch','localtime')='00:00:00'
          AND date(transaction_timestamp/1000,'unixepoch','localtime')=date(created_at/1000,'unixepoch','localtime')
          AND NOT EXISTS(SELECT 1 FROM sms_entries WHERE ledger=transactions.id)
          AND NOT EXISTS(SELECT 1 FROM sms_recent WHERE ledger=transactions.id)""",
        );
      }
    },
  );
  await SmsStore(_db).prune();
  await refreshAccounts();
}

Future<void> migrateCategoryIcons(DatabaseExecutor db) async {
  // Some older builds already stored icons. A saved null means Automatic.
  final columns = await db.rawQuery('PRAGMA table_info(categories)');
  if (columns.any((c) => (c['name'] as String).toLowerCase() == 'icon_key')) {
    return;
  }
  await db.execute('ALTER TABLE categories ADD COLUMN icon_key TEXT');
  for (final key in _defaults.keys) {
    await db.update(
      'categories',
      {'icon_key': key},
      where: 'id = ?',
      whereArgs: ['uuid-$key'],
    );
  }
}

Future<void> _createIndexes(Database db) async {
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_ledger_order ON transactions(transaction_timestamp DESC,id DESC)',
  );
  await db.execute('DROP INDEX IF EXISTS idx_transactions_date');
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_ledger_type_order ON transactions(type,transaction_timestamp DESC,id DESC)',
  );

  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_transactions_category ON transactions(category_id);',
  );
}

const _defaults = {
  'food': 'Food',
  'travel': 'Travel',
  'shopping': 'Shopping',
  'salary': 'Salary',
};

Future<void> _insertDefaultCategories(Database db) async {
  for (final e in _defaults.entries) {
    await db.insert('categories', {
      'id': 'uuid-${e.key}',
      'name': e.value,
      'icon_key': e.key,
    });
  }
}

Future<void> updateCategoryIcon(String id, String? key) async {
  final count = await _db.update(
    'categories',
    {'icon_key': key},
    where: 'id = ?',
    whereArgs: [id],
  );
  if (count != 1) throw StateError('Category no longer exists');
  invalidateCategories();
}

Map<String, Object?> transactionRow(TransactionModel value) => {
  'id': value.id,
  'title': value.title,
  'category_id': value.categoryId,
  'notes': value.notes,
  'amount': value.amount,
  'type': value.type.name,
  'method': value.method.name,
  'account_id': value.accountId ?? defaultAccount(value.method.name),
  'transaction_timestamp': value.transactionTimestamp,
  'created_at': value.createdAt,
};
Future<void> _save(
  TransactionModel value,
  Release? release,
  Future<void> Function(Transaction) write,
) => _db.transaction((tx) async {
  final id = value.accountId ?? defaultAccount(value.method.name);
  requireMoney(
    (await tx.rawQuery('SELECT 1 FROM archived_accounts WHERE id=?', [
      id,
    ])).isEmpty,
    'Restore this account first.',
  );
  await write(tx);
  await resolveShortfall(tx, value.title, release);
});
Future<void> insertATransaction(TransactionModel value, {Release? release}) =>
    _save(value, release, (tx) async {
      await tx.insert(
        'transactions',
        transactionRow(value),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });

Future<List<Map<String, Object?>>> getAllCategories() {
  return _categories ??= _readCategories();
}

// Loan categories are assigned only by the linked agreement workflow.
Future<List<Map<String, Object?>>> entryCategories() async =>
    (await getAllCategories())
        .where((row) => !(row['id'] as String).startsWith('loan-'))
        .toList();

Future<List<Map<String, Object?>>> _readCategories() async {
  try {
    return await _db.rawQuery(
      'SELECT id, name, icon_key FROM categories ORDER BY name',
    );
  } catch (_) {
    invalidateCategories();
    rethrow;
  }
}

Future<void> insertCategory(String name, {String? iconKey}) async {
  final trimmedName = name.trim();
  if (trimmedName.isEmpty) throw ArgumentError("Empty category");
  final normalizedName =
      trimmedName[0].toUpperCase() + trimmedName.substring(1).toLowerCase();

  requireMoney(
    !loanCategories.containsValue(normalizedName),
    'Use Debts & Loans for this category.',
  );
  await _db.insert('categories', {
    'id':
        'uuid-${normalizedName.toLowerCase()}-${DateTime.now().millisecondsSinceEpoch}',
    'name': normalizedName,
    'icon_key': iconKey,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  invalidateCategories();
}

Future<Map<String, Object?>?> getCategoryByName(String name) async {
  final normalized = name.trim().toLowerCase();
  return (await entryCategories())
      .where((row) => (row['name'] as String).toLowerCase() == normalized)
      .firstOrNull;
}

Future<void> deleteSelectedTransactions(Iterable<String> ids) =>
    _checked((tx) async {
      for (final id in ids) {
        await LoanStore.remove(tx, id);
      }
    });

Future<void> deleteTransaction(String transactionId) =>
    deleteSelectedTransactions([transactionId]);

Future<void> updateTransaction(TransactionModel value, {Release? release}) =>
    _save(value, release, (tx) async {
      requireMoney(
        await LoanStore.linked(tx, value.id) == null,
        'Edit this entry through Debts & Loans.',
      );
      final count = await tx.update(
        'transactions',
        {
          'title': value.title,
          'category_id': value.categoryId,
          'notes': value.notes,
          'amount': value.amount,
          'type': value.type.name,
          'method': value.method.name,
          'account_id': value.accountId ?? defaultAccount(value.method.name),
          'transaction_timestamp': value.transactionTimestamp,
        },
        where: 'id = ?',
        whereArgs: [value.id],
      );
      requireMoney(count == 1, "Transaction unavailable.");
    });

Future<void> deleteCategory(String categoryId) async {
  await _checked((tx) async {
    requireMoney(
      (await tx.rawQuery(
        "SELECT 1 FROM categories WHERE id=? AND name IN ('Money lent','Money borrowed','Repayment received','Repayment sent')",
        [categoryId],
      )).isEmpty,
      'This category is reserved for Debts & Loans.',
    );
    await tx.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
  });
  invalidateCategories();
}
