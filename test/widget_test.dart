import 'dart:async';
import 'package:spring_autumn/Pages/ledger_page.dart';
import 'package:spring_autumn/Widgets/Graphs/chart_panel.dart';
import 'package:spring_autumn/Widgets/Graphs/pie_chart.dart';
import 'package:spring_autumn/Widgets/Graphs/chart_model.dart';
import 'package:spring_autumn/Widgets/Graphs/line_chart.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_event.dart';
import 'package:spring_autumn/Bloc/Settings/customization.dart';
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
import 'package:spring_autumn/Widgets/import_export/import_export.dart';

final all = scopeFor(null, null);

class _History implements LedgerQueries {
  @override
  Future<MonthSummary> summary(Scope scope) async => (
    income: 0.0,
    expense: 430.0,
    largest: 1.0,
    days: {12: -80.0, 11: -350.0},
  );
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

class _SlowHistory extends _History {
  final ready = Completer<void>();
  @override
  Future<List<TxRow>> rows(Scope scope, Cursor? after, int limit) async {
    if (scope.start == null) await ready.future;
    return super.rows(scope, after, limit);
  }
}

class _SlowCharts extends _History {
  final requests = <Completer<Map<String, double>>>[];
  @override
  Future<Map<String, double>> categories(Scope scope) {
    final request = Completer<Map<String, double>>();
    requests.add(request);
    return request.future;
  }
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
    'Long pressing the date keeps the last rows until All time is ready',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final q = _SlowHistory();
      q.data.first['transaction_timestamp'] = DateTime(
        2026,
        4,
        2,
      ).millisecondsSinceEpoch;
      final bloc = _Bloc(q);
      final period = ValueNotifier<DateFilter?>(
        DateFilter(DateTime(2026, 3), DateFilterMode.month),
      );
      addTearDown(bloc.close);
      addTearDown(period.dispose);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<TransactionBloc>.value(value: bloc),
            BlocProvider(create: (_) => CurrencyCubit()),
            BlocProvider(
              create: (_) =>
                  CustomizationCubit(null)..update(Option.showCharts, false),
            ),
          ],
          child: MaterialApp(
            home: LedgerPage(
              type: model.Type.expense,
              period: period,
              query: null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Row 1'), findsOneWidget);
      await tester.longPress(find.text('Mar 2026'));
      await tester.pump();
      expect(period.value, isNull);
      expect(find.text('Row 1'), findsOneWidget);
      expect(find.text('Row 1').hitTestable(), findsNothing);
      q.ready.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Row 0'), findsOneWidget);
      expect(
        tester
            .widget<SliverFadeTransition>(
              find.byType(SliverFadeTransition).first,
            )
            .opacity
            .value,
        1,
      );
      await tester.pumpAndSettle();
    },
  );
  testWidgets('Twelve collapsed months stay stable beyond the six-page cache', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final q = _History(), bloc = _Bloc(q);
    final options = CustomizationCubit(null)..update(Option.collapse, true);
    addTearDown(bloc.close);
    addTearDown(options.close);
    q.data.length = 300;
    for (final (i, row) in q.data.indexed) {
      row['transaction_timestamp'] = DateTime(
        2026,
        12 - i ~/ 25,
        10,
      ).millisecondsSinceEpoch;
    }
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<TransactionBloc>.value(value: bloc),
          BlocProvider.value(value: options),
          BlocProvider(create: (_) => CurrencyCubit()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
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
    Future<void> settle() async {
      await tester.pumpAndSettle(
        const Duration(milliseconds: 40),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 3),
      );
    }

    await settle();
    for (final name in [
      'December',
      'November',
      'October',
      'September',
      'August',
      'July',
      'June',
      'May',
      'April',
      'March',
      'February',
      'January',
    ]) {
      if (find.text('Show more').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text('Show more'));
        await tester.tap(find.text('Show more'));
        await settle();
      }
      final header = find.text('$name 2026');
      await tester.ensureVisible(header);
      await tester.tap(header);
      await settle();
    }
    expect(q.calls, 12);
    expect(bloc.feed(all).residentPages, lessThanOrEqualTo(6));
    await tester.tap(find.text('December 2026'));
    await settle();
    expect(find.text('Row 0'), findsOneWidget);
    expect(q.calls, 13);
  });

  testWidgets(
    'Ledger reserves chart space and keeps the last plot through rapid date changes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final queries = _SlowCharts();
      final bloc = _Bloc(queries);
      final period = ValueNotifier<DateFilter?>(null);
      addTearDown(bloc.close);
      addTearDown(period.dispose);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<TransactionBloc>.value(value: bloc),
            BlocProvider(create: (_) => CurrencyCubit()),
          ],
          child: MaterialApp(
            home: LedgerPage(
              type: model.Type.expense,
              period: period,
              query: null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final panel = find.byType(ChartPanel);
      final plot = find.byType(CategoryDonut);
      final height = tester.getSize(panel).height;
      expect(height, greaterThan(200));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      queries.requests.single.complete({'food': 430});
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).height, height);
      double total() => tester.widget<CategoryDonut>(plot).data.total;
      expect(total(), 430);
      period.value = DateFilter(DateTime(2026, 3), DateFilterMode.month);
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(total(), 430);
      expect(find.text('View breakdown').hitTestable(), findsNothing);
      period.value = DateFilter(DateTime(2026, 3, 12), DateFilterMode.day);
      await tester.pump();
      expect(total(), 430);
      queries.requests[2].complete({'food': 80});
      await tester.pumpAndSettle();
      expect(total(), 80);
      queries.requests[1].complete({'food': 250});
      await tester.pumpAndSettle();
      expect(total(), 80);
      period.value = null;
      await tester.pump();
      expect(total(), 430);
      expect(queries.requests.length, 3);
    },
  );
  testWidgets(
    'Group controls, gesture selection and cancellation preserve the cached feed',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final q = _History(), bloc = _Bloc(q);
      final options = CustomizationCubit(null);
      addTearDown(options.close);
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<TransactionBloc>.value(value: bloc),
            BlocProvider.value(value: options),
            BlocProvider(create: (_) => CurrencyCubit()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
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
      expect(find.text('Row 0'), findsOneWidget);
      bloc.add(const CategoryIconChanged('food', 'gift'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.card_giftcard_rounded), findsWidgets);
      bloc.add(const CategoryIconChanged('food', null));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.card_giftcard_rounded), findsNothing);
      expect(find.text('F'), findsWidgets);
      expect(q.calls, 1);
      options.update(Option.grouping, 'Day');
      options.update(Option.collapse, true);
      options.update(Option.relative, false);
      await tester.pumpAndSettle();
      final day = find.textContaining('12 Mar 2026');
      final month = find.text('March 2026');
      final gap =
          tester.getTopLeft(find.text('Row 1')).dy -
          tester.getTopLeft(find.text('Row 0')).dy;
      await tester.tap(day);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final partial =
          tester.getTopLeft(find.text('Row 1')).dy -
          tester.getTopLeft(find.text('Row 0')).dy;
      expect(partial, inExclusiveRange(0, gap));
      await tester.tap(day);
      await tester.pumpAndSettle();
      expect(find.text('Row 0'), findsOneWidget);
      await tester.tap(day);
      await tester.pumpAndSettle();
      expect(find.text('Row 0'), findsNothing);
      await tester.tap(month);
      await tester.pumpAndSettle();
      expect(day, findsNothing);
      await tester.tap(month);
      await tester.pumpAndSettle();
      expect(day, findsOneWidget);
      expect(find.text('Row 0'), findsNothing);
      await tester.tap(find.textContaining('12 Mar 2026'));
      await tester.pumpAndSettle();
      options.update(Option.style, 'Minimal');
      options.update(Option.grouping, 'None');
      await tester.pumpAndSettle();
      expect(find.textContaining('12 Mar 2026'), findsNothing);
      await tester.longPress(find.text('Row 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Row 1'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.byTooltip('Delete selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cancel selection'));
      await tester.pumpAndSettle();
      expect(find.text('Row 0'), findsOneWidget);
      expect(q.calls, 1);
      expect(bloc.feed(all).length, 25);
      await tester.drag(find.text('Row 0'), const Offset(-395, 0));
      await tester.pumpAndSettle();
      expect(find.text('Delete Transaction?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      options.update(Option.right, 'Select');
      await tester.pumpAndSettle();
      await tester.drag(find.text('Row 0'), const Offset(395, 0));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(q.calls, 1);
    },
  );
  test('Search includes older titles and notes and respects filters', () async {
    final q = _History();
    q.data.last['notes'] = 'Payment #43%';
    final filtered = scopeFor('expense', null, search: '#43%');
    final feed = TransactionFeed(filtered, q);
    await feed.load();
    expect(feed.length, 1);
    expect(feed.at(0).row?['title'], 'Row 429');
    expect(
      scopeFor('income', null, search: 'payment').includes(q.data.last),
      isFalse,
    );
    expect(
      scopeFor(null, null, search: 'ROW 429').includes(q.data.last),
      isTrue,
    );
    feed.dispose();
  });

  test('Category IDs keep colors and distinct totals across filters', () {
    const settings = Customization();
    const labels = {'a': 'Food', 'b': 'Food'};
    final both = ChartModel(
      {'b': 10, 'a': 30},
      labels,
      settings,
      Brightness.dark,
    );
    final filtered = ChartModel({'a': 25}, labels, settings, Brightness.dark);
    expect(both.slices.length, 2);
    expect(both.slices.first.id, 'a');
    expect(both.share(both.slices.first), '75.0%');
    expect(both.slices.first.color, filtered.slices.single.color);
    expect(both.total, 40);
  });
  test('A category or title match still respects the type, day and hour', () {
    final day = DateFilter(DateTime(2026, 3, 12), DateFilterMode.day);
    final match = CategoryMatch(['food']);
    final scope = scopeFor(
      'expense',
      day,
      search: 'food',
      categories: match,
      hour: 5,
    );
    final row = {
      'title': 'coffee',
      'category_id': 'food',
      'type': 'expense',
      'transaction_timestamp': DateTime(
        2026,
        3,
        12,
        5,
        59,
      ).millisecondsSinceEpoch,
    };
    expect(scope.includes(row), true);
    expect(scope.includes({...row, 'type': 'income'}), false);
    expect(
      scope.includes({...row, 'category_id': 'other', 'title': 'Food order'}),
      true,
    );
    expect(
      scope.includes({
        ...row,
        'transaction_timestamp': DateTime(
          2026,
          3,
          12,
          6,
        ).millisecondsSinceEpoch,
      }),
      false,
    );
    expect(
      scopeFor(
        'expense',
        day,
        categories: match,
      ).includes({...row, 'category_id': 'other', 'title': 'Food'}),
      false,
    );
  });
  testWidgets('A day trend drills down to the selected hour only', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final q = _History();
    final bloc = _Bloc(q);
    addTearDown(bloc.close);
    final day = DateFilter(DateTime(2026, 3, 12), DateFilterMode.day);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<TransactionBloc>.value(value: bloc),
          BlocProvider(create: (_) => CurrencyCubit()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ExpenseLineChartCard(type: model.Type.expense, filter: day),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hourly trend'), findsOneWidget);
    await tester.tap(find.text('View breakdown'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('03:00').last);
    await tester.pumpAndSettle();
    final feed = tester.widget<RecentTransactions>(
      find.byType(RecentTransactions),
    );
    expect(feed.hour, 3);
    expect(feed.dateFilter, day);
    expect(feed.filter, TransactionFilter.expense);
    expect(find.text('No matching transactions'), findsOneWidget);
  });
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
      expect(find.text('Monthly trend'), findsOneWidget);
      await tester.tap(find.byTooltip('Expand trend'));
      await tester.pumpAndSettle();
      expect(find.text('Monthly trend'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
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
        expect(f.length, 25);
        expect(f.at(24).row, q.data[24]);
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
      expect(f.length, 25);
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
      expect(f.length, 25);
      q.fail = false;
      await f.load(retry: true);
      expect(f.length, 50);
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
    final old = q.data[37];
    final updated = {
      ...old,
      'type': 'income',
      'transaction_timestamp': DateTime(2026, 4).millisecondsSinceEpoch,
    };
    for (final feed in [f, expense, income]) {
      feed.apply(old, updated);
    }
    expect(f.at(0).row, updated);
    expect(f.length, 50);
    expect(expense.length, 49);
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
          BlocProvider(
            create: (_) =>
                CustomizationCubit(null)..update(Option.grouping, 'Day'),
          ),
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
    final edge = tester.getSize(find.byType(CustomScrollView)).width - 16;
    expect(
      tester.getTopRight(find.textContaining('430.00')).dx,
      closeTo(edge, 1),
    );
    expect(
      tester.getTopRight(find.textContaining('80.00').first).dx,
      closeTo(edge, 1),
    );
    for (var i = 0; i < 10 && q.calls == 1; i++) {
      controller.jumpTo(controller.offset + 400);
      await tester.pumpAndSettle();
    }
    expect(q.calls, 2);
    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Row 0'), findsOneWidget);
    expect(q.netCalls, 1);
    final feed = bloc.feed(all);
    final added = {
      ...q.data.first,
      'id': 'new',
      'title': 'New row',
      'transaction_timestamp': DateTime(2026, 3, 13).millisecondsSinceEpoch,
    };
    feed.apply(null, added);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('New row'), findsOneWidget);
    await tester.pumpAndSettle();
    final edited = {...added, 'title': 'Updated row'};
    feed.apply(added, edited);
    await tester.pumpAndSettle();
    expect(find.text('Updated row'), findsOneWidget);
    feed.apply(edited, null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('Updated row'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Updated row'), findsNothing);
    expect(find.text('Row 0'), findsOneWidget);
    expect(q.calls, 2);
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
        'account': 'My Bank',
        'account_kind': 'bank',
        'notes': 'a,b\n"quoted"',
        'category': 'Food',
      };
      await file.writeAsString(
        'header\r\n${encodeLedgerCsv([row])}\r\nbad,Food,,NaN,income,cash,1',
      );
      final parsed = await parseLedgerCsv(file.path);
      expect(parsed.skipped, 1);
      expect(parsed.records.single['title'], '001');
      expect(parsed.records.single['account'], 'My Bank');
      expect(parsed.records.single['account_kind'], 'bank');
      expect(parsed.records.single['notes'], row['notes']);
    },
  );
}
