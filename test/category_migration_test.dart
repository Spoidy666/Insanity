import 'package:flutter_test/flutter_test.dart';
import 'package:spring_autumn/Database/database_helper.dart';
import 'package:sqflite/sqflite.dart';

class _Categories extends Fake implements DatabaseExecutor {
  _Categories({required this.hasIcons});
  bool hasIcons;
  final writes = <String, Object?>{};

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    expect(sql, 'PRAGMA table_info(categories)');
    return [
      {'name': 'id'},
      {'name': 'name'},
      if (hasIcons) {'name': 'icon_key'},
    ];
  }

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {
    expect(sql, 'ALTER TABLE categories ADD COLUMN icon_key TEXT');
    expect(hasIcons, isFalse, reason: 'Duplicate column');
    hasIcons = true;
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    expect(table, 'categories');
    expect(where, 'id = ?');
    expect(hasIcons, isTrue);
    writes[whereArgs!.single as String] = values['icon_key'];
    return 1;
  }
}

void main() {
  test(
    'An older database with icon_key keeps manual and automatic icons',
    () async {
      final db = _Categories(hasIcons: true);
      await migrateCategoryIcons(db);
      expect(db.writes, isEmpty);
    },
  );

  test(
    'Upgrade adds the column and seeds only the original categories once',
    () async {
      final db = _Categories(hasIcons: false);
      await migrateCategoryIcons(db);
      expect(db.writes, {
        'uuid-food': 'food',
        'uuid-travel': 'travel',
        'uuid-shopping': 'shopping',
        'uuid-salary': 'salary',
      });
      db.writes.clear();
      await migrateCategoryIcons(db);
      expect(db.writes, isEmpty);
    },
  );
}
