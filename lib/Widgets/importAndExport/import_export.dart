import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sqflite/sqflite.dart' show Database;
import '../../Bloc/transactions/transaction__event.dart';
import '../../Bloc/transactions/transaction_bloc.dart';
import '../../Database/ledger_queries.dart';
import 'dart:io';
import '../../Database/savings_store.dart' show checkReserves;
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:spring_autumn/Database/database_helper.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';
import 'package:uuid/uuid.dart';

Future<void> showImportCsvDialog(BuildContext context) async {
  showMotionDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Import Transactions'),
      content: const Text(
        'Select a CSV file to import transactions.\n'
        'Duplicate or invalid rows will be skipped.',
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: CustomButtonOne(
                type: ButtonType.secondary,
                text: "Cancel",
                onTap: () => Navigator.pop(context),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: CustomButtonOne(
                text: "Import CSV",
                onTap: () async {
                  Navigator.pop(context);
                  await importCsvTransactions(context);
                },
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

typedef ImportData = ({List<TxRow> records, int skipped});
Future<ImportData> parseLedgerCsv(String path) async {
  final file = File(path);
  final records = <TxRow>[];
  final csvString = await file.readAsString();

  final rows = const CsvToListConverter(
    shouldParseNumbers: false,
    eol: '\n',
  ).convert(csvString.replaceAll('\r\n', '\n'));

  final uuid = const Uuid();

  int skipped = 0;

  for (int i = 1; i < rows.length; i++) {
    try {
      final row = rows[i];
      final title = row[0].toString().trim();
      String rawCat = row[1].toString().trim();
      if (rawCat.isEmpty) rawCat = "Misc";
      final categoryName =
          rawCat[0].toUpperCase() + rawCat.substring(1).toLowerCase();

      final notes = row[2]?.toString().trim();
      final rawAmount = num.tryParse(row[3].toString().trim()) ?? double.nan;
      final double amount = rawAmount.toDouble().abs();

      final typeStr = row[4].toString().trim().toLowerCase();
      final methodStr = row[5].toString().trim().toLowerCase();
      final type = typeStr.contains('income') ? Type.income : Type.expense;
      Method method;
      if (methodStr.contains('upi') ||
          methodStr.contains('online') ||
          methodStr.contains('gpay')) {
        method = Method.upi;
      } else if (methodStr.contains('card') || methodStr.contains('bank')) {
        method = Method.card;
      } else {
        method = Method.cash;
      }

      final stamp = int.tryParse(row[6].toString().trim());
      if (title.isEmpty ||
          !amount.isFinite ||
          stamp == null ||
          stamp.abs() > 8640000000000000) {
        skipped++;
        continue;
      }
      records.add({
        'id': uuid.v4(),
        'title': title,
        'category': categoryName,
        'notes': notes,
        'amount': amount,
        'type': type.name,
        'method': method.name,
        if (row.length >= 9 &&
            ['cash', 'bank', 'wallet'].contains(row[8].toString().trim())) ...{
          'account': row[7].toString().trim(),
          'account_kind': row[8].toString().trim(),
        },
        'transaction_timestamp': stamp,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    } on RangeError {
      skipped++;
    }
  }
  return (records: records, skipped: skipped);
}

Future<int> importRows(Database db, List<TxRow> rows) async {
  if (rows.isEmpty) return 0;
  return db.transaction((txn) async {
    final accounts = {
      for (final a in await txn.query('accounts'))
        (a['name'] as String).toLowerCase(): a['id'] as String,
    };
    final existing = await txn.query('categories', columns: ['id', 'name']);
    final ids = {
      for (final c in existing)
        (c['name'] as String).toLowerCase(): c['id'] as String,
    };
    Future<int> count() async =>
        (await txn.rawQuery('SELECT COUNT(*) n FROM transactions')).single['n']
            as int;
    final before = await count();
    var batch = txn.batch();
    for (final row in rows) {
      final name = row['category'] as String;
      final id = ids.putIfAbsent(name.toLowerCase(), () {
        final id = const Uuid().v4();
        batch.insert('categories', {'name': name, 'id': id});
        return id;
      });
      final accountName = row['account'] as String? ?? '';
      final accountId = accountName.isEmpty
          ? defaultAccount(row['method'] as String)
          : accounts.putIfAbsent(accountName.toLowerCase(), () {
              final key = const Uuid().v4();
              batch.insert('accounts', {
                'id': key,
                'name': accountName,
                'kind': row['account_kind'],
                'icon': row['account_kind'],
              });
              return key;
            });
      final key = [
        row['title'],
        row['amount'],
        id,
        row['transaction_timestamp'],
        row['type'],
        row['method'],
        accountId,
      ];
      batch.rawInsert(
        """INSERT INTO transactions(id,notes,created_at,title,amount,category_id,transaction_timestamp,type,method,account_id)
 SELECT ?,?,?,?,?,?,?,?,?,? WHERE NOT EXISTS (
 SELECT 1 FROM transactions INDEXED BY idx_ledger_type_order WHERE title=? AND amount=? AND category_id=? AND transaction_timestamp=? AND type=? AND method=? AND account_id=?)""",
        [row['id'], row['notes'], row['created_at'], ...key, ...key],
      );
      if (batch.length >= 400) {
        await batch.commit(noResult: true);
        batch = txn.batch();
      }
    }
    if (batch.length > 0) await batch.commit(noResult: true);
    await checkReserves(txn);
    return await count() - before;
  });
}

Future<void> importCsvTransactions(BuildContext context) async {
  final bloc = context.read<TransactionBloc>();
  try {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
    );
    if (result == null) return;
    final parsed = await compute(parseLedgerCsv, result.files.single.path!);
    final imported = await importRows(ledgerDatabase, parsed.records);
    await refreshAccounts();
    invalidateCategories();
    if (imported > 0 && !bloc.isClosed) bloc.add(const LoadTransactions());
    final skipped = parsed.skipped + parsed.records.length - imported;
    if (context.mounted)
      CustomSnackbar.show(
        context,
        message: 'Import completed. Imported: $imported. Skipped: $skipped',
        type: imported > 0 ? SnackbarType.success : SnackbarType.error,
      );
  } catch (_) {
    if (context.mounted)
      CustomSnackbar.show(
        context,
        message: 'Could not import this CSV.',
        type: SnackbarType.error,
      );
  }
}

String encodeLedgerCsv(List<TxRow> rows) {
  return const ListToCsvConverter().convert([
    for (final r in rows)
      [
        r['title'],
        r['category'],
        r['notes'] ?? '',
        r['amount'],
        r['type'],
        r['method'],
        r['transaction_timestamp'],
        r['account'] ?? '',
        r['account_kind'] ?? '',
      ],
  ]);
}

Future<void> exportTransactionsToCsv(BuildContext context) async {
  try {
    final directory = Platform.isAndroid
        ? await getApplicationDocumentsDirectory()
        : await getDownloadsDirectory();
    if (directory == null) return;
    final path =
        directory.path +
        '/transactions_export_' +
        DateTime.now().millisecondsSinceEpoch.toString() +
        '.csv';
    final file = File(path);
    final written = await ledgerDatabase.transaction((txn) async {
      final query = LedgerQueries(txn);
      Cursor? cursor;
      IOSink? sink;
      try {
        while (true) {
          final rows = await query.exportPage(cursor);
          if (rows.isEmpty) break;
          sink ??= file.openWrite()
            ..write(
              'title,category,notes,amount,type,method,transaction_timestamp,account,account_kind',
            );
          sink.write('\r\n');
          sink.write(await compute(encodeLedgerCsv, rows));
          await sink.flush();
          cursor = cursorOf(rows.last);
          if (rows.length < 1000) break;
        }
        return sink != null;
      } finally {
        await sink?.close();
      }
    });
    if (!context.mounted) return;
    if (!written) {
      CustomSnackbar.show(context, message: 'No transactions to export');
      return;
    }
    if (Platform.isAndroid) {
      await Share.shareXFiles([XFile(path)], text: 'Transactions export');
    } else {
      CustomSnackbar.show(
        context,
        message: 'Exported to $path',
        type: SnackbarType.success,
      );
    }
  } catch (_) {
    if (context.mounted)
      CustomSnackbar.show(
        context,
        message: 'Could not export transactions.',
        type: SnackbarType.error,
      );
  }
}
