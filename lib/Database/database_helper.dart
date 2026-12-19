import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

late Database _db;
Database get ledgerDatabase => _db;
Future<List<Map<String, Object?>>>? _categories;
void invalidateCategories() => _categories = null;

Future<void> initializeDatabase() async {
  final dbPath = await getDatabasesPath();
  final path = join(dbPath, 'transaction.db');

  _db = await openDatabase(
    path,
    version: 4,
    onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    },
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE categories (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL UNIQUE
        );
      ''');

      await db.execute('''
        CREATE TABLE transactions (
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

      await _createIndexes(db);
      await _insertDefaultCategories(db);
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
    },
  );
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

Future<void> _insertDefaultCategories(Database db) async {
  await db.insert('categories', {'id': 'uuid-food', 'name': 'Food'});
  await db.insert('categories', {'id': 'uuid-travel', 'name': 'Travel'});
  await db.insert('categories', {'id': 'uuid-shopping', 'name': 'Shopping'});
  await db.insert('categories', {'id': 'uuid-salary', 'name': 'Salary'});
}

Map<String, Object?> transactionRow(TransactionModel value) => {
  'id': value.id,
  'title': value.title,
  'category_id': value.categoryId,
  'notes': value.notes,
  'amount': value.amount,
  'type': value.type.name,
  'method': value.method.name,
  'transaction_timestamp': value.transactionTimestamp,
  'created_at': value.createdAt,
};
Future<void> insertATransaction(TransactionModel value) async {
  await _db.insert(
    'transactions',
    transactionRow(value),
    conflictAlgorithm: ConflictAlgorithm.abort,
  );
}

Future<List<Map<String, Object?>>> getAllCategories() {
  return _categories ??= _readCategories();
}

Future<List<Map<String, Object?>>> _readCategories() async {
  try {
    return await _db.rawQuery('SELECT id, name FROM categories ORDER BY name');
  } catch (_) {
    invalidateCategories();
    rethrow;
  }
}

Future<void> insertCategory(String name) async {
  final trimmedName = name.trim();
  if (trimmedName.isEmpty) throw ArgumentError("Empty category");
  final normalizedName =
      trimmedName[0].toUpperCase() + trimmedName.substring(1).toLowerCase();

  await _db.insert('categories', {
    'id':
        'uuid-${normalizedName.toLowerCase()}-${DateTime.now().millisecondsSinceEpoch}',
    'name': normalizedName,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  invalidateCategories();
}

Future<Map<String, Object?>?> getCategoryByName(String name) async {
  final normalized = name.trim().toLowerCase();
  return (await getAllCategories())
      .where((row) => (row['name'] as String).toLowerCase() == normalized)
      .firstOrNull;
}

Future<void> deleteTransaction(String transactionId) async {
  await _db.delete('transactions', where: 'id = ?', whereArgs: [transactionId]);
}

Future<void> updateTransaction(TransactionModel value) async {
  await _db.update(
    'transactions',
    {
      'title': value.title,
      'category_id': value.categoryId,
      'notes': value.notes,
      'amount': value.amount,
      'type': value.type.name,
      'method': value.method.name,
      'transaction_timestamp': value.transactionTimestamp,
    },
    where: 'id = ?',
    whereArgs: [value.id],
  );
}

Future<void> deleteCategory(String categoryId) async {
  await _db.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
  invalidateCategories();
}
