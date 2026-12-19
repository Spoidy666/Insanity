import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_feed.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_state.dart';
import 'package:spring_autumn/Database/ledger_queries.dart';
import 'package:spring_autumn/Model/transaction_model.dart' as model show Type;
import 'package:spring_autumn/Pages/visual_representation_page.dart';
import 'package:spring_autumn/Model/transaction_model.dart'
    show DateFilter, DateFilterMode;
import 'package:spring_autumn/Widgets/Transaction/recent_transactions.dart';
import 'package:spring_autumn/Widgets/importAndExport/import_export.dart';

final all = scopeFor(null, null);

class _History implements LedgerQueries {
  final data = List<TxRow>.generate(
    430,
    (i) => {
      'id': (999 - i).toString(),
      'title': 'Row $i',
      'category_id': 'food',
      'amount': 1.0,
      'type': 'expense',
      'method': 'cash',
      'created_at': 1,
      'transaction_timestamp':
          DateTime(2026, 3, 12).millisecondsSinceEpoch - i ~/ 80,
    },
  );
  int calls = 0, netCalls = 0;
  int groupCalls = 0, seriesCalls = 0;
  @override
  Future<Map<String, double>> categories(Scope scope) async {
    groupCalls++;
    return {'food': 430};
  }

  @override
  Future<Map<int, double>> series(Scope scope) async {
    seriesCalls++;
    return {for (int i = 1; i <= 12; i++) i: i == 3 ? 430.0 : 0.0};
  }

  bool fail = false;
  @override
  Future<List<TxRow>> rows(Scope scope, Cursor? after, int limit) async {
    calls++;
    if (fail) throw StateError('offline');
    return data
        .where(scope.includes)
        .where((r) => after == null || compareKeys(cursorOf(r), after) > 0)
        .take(limit)
        .toList();
  }

  @override
  Future<double> net(Scope scope) async {
    netCalls++;
    return -430;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Bloc extends TransactionBloc {
  _Bloc(_History history) : super(queries: history) {
    emit(
      TransactionLoaded(
        (cash: -430.0, card: 0.0, upi: 0.0, income: 0.0, expense: 430.0),
        {'food': 'Food'},
      ),
    );
  }
}

void main() {
  testWidgets(
    'Charts share a category query and never request the transaction list',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final q = _History();
      final bloc = _Bloc(q);
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<TransactionBloc>.value(value: bloc),
            BlocProvider(create: (_) => CurrencyCubit()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: ChartsSection(type: model.Type.expense, dateFilter: null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -430));
      await tester.pumpAndSettle();
      expect(find.text('Monthly Expenses'), findsOneWidget);
      expect(q.calls, 0);
      expect(q.groupCalls, 1);
      expect(q.seriesCalls, 1);
      bloc.didHaveMemoryPressure();
      await bloc.categories(scopeFor('expense', null));
      expect(q.groupCalls, 2);
    },
  );
  test(
    'Day and month filters include the first instant and exclude the next period',
    () {
      final leap = DateTime(2024, 2, 29, 21);
      for (final mode in [DateFilterMode.day, DateFilterMode.month]) {
        final scope = scopeFor('expense', DateFilter(leap, mode));
        expect(
          scope.start,
          DateTime(
            2024,
            2,
            mode == DateFilterMode.day ? 29 : 1,
          ).millisecondsSinceEpoch,
        );
        expect(scope.end, DateTime(2024, 3).millisecondsSinceEpoch);
        expect(
          scope.includes({
            'type': 'expense',
            'transaction_timestamp': scope.start,
          }),
          isTrue,
        );
        expect(
          scope.includes({
            'type': 'expense',
            'transaction_timestamp': scope.end,
          }),
          isFalse,
        );
      }
    },
  );
  test(
    'Repeated deletes refill the first page without fragmenting the cache',
    () async {
      final q = _History();
      final f = TransactionFeed(all, q);
      await f.load();
      for (var i = 0; i < 18; i++) {
        final row = q.data.removeAt(0);
        f.apply(row, null);
        await Future<void>.delayed(Duration.zero);
        expect(f.pageCount, 1);
        expect(f.length, 50);
        expect(f.at(49).row, q.data[49]);
      }
    },
  );
  test(
    'Equal timestamps, single flight, bounded cache and reverse scrolling',
    () async {
      final q = _History();
      final f = TransactionFeed(all, q);
      await Future.wait([f.load(), f.load()]);
      expect(q.calls, 1);
      expect(f.length, 50);
      while (f.more) {
        await f.load();
      }
      expect(f.length, 430);
      expect(f.residentPages, 6);
      f.trim();
      expect(f.residentPages, 2);
      for (var i = 429; i >= 0; i--) {
        final item = f.at(i);
        if (item.row == null) await f.load(page: item.page);
        expect(f.at(i).row, q.data[i]);
      }
      expect(f.residentPages, 6);
    },
  );
  test(
    'A reset ignores outstanding pages and a failed append can retry',
    () async {
      final q = _History();
      final f = TransactionFeed(all, q);
      final pending = f.load();
      f.reset();
      await pending;
      expect(f.length, 0);
      await f.load();
      q.fail = true;
      await f.load();
      expect(f.failed, true);
      expect(f.length, 50);
      q.fail = false;
      await f.load(retry: true);
      expect(f.length, 100);
    },
  );
  test('Edits move across pages and types without reloading history', () async {
    final q = _History();
    final f = TransactionFeed(all, q);
    final expense = TransactionFeed(scopeFor('expense', null), q);
    final income = TransactionFeed(scopeFor('income', null), q);
    for (final feed in [f, expense, income]) {
      await feed.load();
      await feed.load();
    }
    final old = q.data[73];
    final updated = {
      ...old,
      'type': 'income',
      'transaction_timestamp': DateTime(2026, 4).millisecondsSinceEpoch,
    };
    for (final feed in [f, expense, income]) {
      feed.apply(old, updated);
    }
    expect(f.at(0).row, updated);
    expect(f.length, 100);
    expect(expense.length, 99);
    expect(income.at(0).row, updated);
    f.apply(updated, null);
    expect(f.at(0).row, q.data.first);
    expect(q.calls, 5);
  });
  testWidgets('Scrolling prefetches once and the month covers all 430 rows', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final q = _History();
    final bloc = _Bloc(q);
    addTearDown(bloc.close);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<TransactionBloc>.value(value: bloc),
          BlocProvider(create: (_) => CurrencyCubit()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              controller: controller,
              slivers: const [
                RecentTransactions(
                  filter: TransactionFilter.all,
                  dateFilter: null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(q.calls, 1);
    expect(find.textContaining('430.00'), findsOneWidget);
    for (var i = 0; i < 10 && q.calls == 1; i++) {
      controller.jumpTo(controller.offset + 400);
      await tester.pumpAndSettle();
    }
    expect(q.calls, 2);
    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Row 0'), findsOneWidget);
    expect(q.netCalls, 1);
  });
  test(
    'CSV round trip preserves quoted text and skips invalid amounts',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/ledger.csv');
      final row = {
        ..._History().data.first,
        'title': '001',
        'notes': 'a,b\n"quoted"',
        'category': 'Food',
      };
      await file.writeAsString(
        'header\r\n${encodeLedgerCsv([row])}\r\nbad,Food,,NaN,income,cash,1',
      );
      final parsed = await parseLedgerCsv(file.path);
      expect(parsed.skipped, 1);
      expect(parsed.records.single['title'], '001');
      expect(parsed.records.single['notes'], row['notes']);
    },
  );
}
