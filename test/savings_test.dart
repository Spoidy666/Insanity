import 'package:spring_autumn/Widgets/Transaction/release_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Model/savings.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Bloc/savings_cubit.dart';
import 'package:spring_autumn/Database/ledger_queries.dart';
import 'package:spring_autumn/Database/savings_store.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Pages/savings_page.dart';

class _Queries extends Fake implements LedgerQueries {}

class _Store extends Fake implements SavingsStore {
  Goal? goal;
  @override
  Future<void> deleteGoal(String id) async {
    expect(goal?.id, id);
    goal = null;
  }

  @override
  Future<Overview> overview() async => Overview(
    [const Account(cashId, 'Cash', 'cash', AccountKind.cash, 100000, 0, 0)],
    [if (goal != null) goal!],
    {},
    {},
    DateTime.now(),
  );
  @override
  Future<void> saveGoal(
    Goal g, {
    bool create = false,
    int initial = 0,
    String? account,
  }) async {
    goal = g;
  }

  @override
  Future<List<RowData>> history(
    String id, {
    required bool goal,
    RowData? after,
  }) async => [];
}

void main() {
  const request = ReleaseRequest('a', 'Cash', 900, {
    'one': (name: 'Bike', held: 600),
    'two': (name: 'Laptop', held: 500),
  });
  test('Allow surplus without overdrawing goals or underfunding', () {
    for (final split in [
      {'one': 700, 'two': 200},
      {'one': 400},
      {'three': 900},
    ]) {
      expect(() => request.validate(split), throwsA(isA<MoneyError>()));
    }
    request.validate({'one': 400, 'two': 500});
    request.validate({'one': 600, 'two': 400});
  });
  testWidgets('Cancel or split a shortfall across two goals', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final attempts = <Release?>[];
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => CurrencyCubit(),
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => saveWithSavings(context, (r) async {
                  attempts.add(r);
                  if (r == null) throw request;
                }),
                child: const Text('Pay'),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String text) async {
      final f = find.text(text);
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap('Pay');
    await tap('Cancel');
    expect(attempts, [null]);
    await tap('Pay');
    await tester.enterText(find.byType(TextField).first, '6');
    await tester.enterText(find.byType(TextField).last, '5');
    await tester.pumpAndSettle();
    await tap('Withdraw and save transaction');
    expect(attempts.last!.parts, {'one': 600, 'two': 500});
  });
  final jan = DateTime(2026, 1, 1), feb = DateTime(2026, 2, 1);
  Goal laptop({
    int saved = 0,
    int? fixed,
    GoalStatus status = GoalStatus.active,
  }) => Goal(
    id: 'l',
    name: 'Laptop',
    icon: 'laptop',
    start: jan,
    target: 6000000,
    installment: fixed,
    deadline: fixed == null ? DateTime(2026, 6, 30) : null,
    saved: saved,
    status: status,
  );
  test(
    'Fixed deadlines recalculate after misses, partial deposits and extra payments',
    () {
      expect(laptop().plan(jan, 0)!.amount, 1000000);
      expect(laptop().plan(feb, 0)!.amount, 1200000);
      expect(laptop(saved: 400000).plan(feb, 400000)!.amount, 800000);
      final early = laptop(saved: 2000000).plan(feb, 2000000)!;
      expect(early.amount, 1000000);
      expect(early.due, DateTime(2026, 3, 31));
      expect(laptop().plan(DateTime(2026, 8), 0)!.amount, 6000000);
      expect(laptop(saved: 6000000).plan(jan, 0), isNull);
      expect(laptop(status: GoalStatus.paused).plan(jan, 0), isNull);
    },
  );
  test(
    'Fixed deposits move finish date and partial deposits reduce the current amount',
    () {
      expect(
        laptop(fixed: 1000000).plan(feb, 0)!.completion,
        DateTime(2026, 7, 31),
      );
      expect(
        laptop(fixed: 1000000, saved: 300000).plan(jan, 300000)!.amount,
        700000,
      );
      expect(
        laptop(fixed: 1000000, saved: 5900000).plan(jan, 0)!.amount,
        100000,
      );
    },
  );
  test('General savings, leap days and weekly periods', () {
    final g = Goal(
      id: 'a',
      name: 'Emergency',
      icon: 'reserve',
      start: DateTime(2024, 1, 31),
    );
    expect(g.plan(jan, 0), isNull);
    expect(g.boundary(1), DateTime(2024, 2, 29));
    expect(g.boundary(2), DateTime(2024, 3, 31));
    for (final f in [Frequency.daily, Frequency.weekly]) {
      final p = Goal(
        id: 'b',
        name: 'Test',
        icon: 'reserve',
        start: jan,
        frequency: f,
        installment: 100,
      ).plan(jan, 0)!;
      expect(p.due, DateTime(2026, 1, f == Frequency.daily ? 1 : 7));
      expect(p.completion, isNull);
    }
  });
  testWidgets(
    'Create general savings, open its ledger and visit accounts on a compact screen',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 680);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = _Store();
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => CurrencyCubit()),
            BlocProvider(create: (_) => TransactionBloc(queries: _Queries())),
            BlocProvider(
              create: (c) => SavingsCubit(store, c.read<TransactionBloc>()),
            ),
          ],
          child: const MaterialApp(home: SavingsPage()),
        ),
      );
      Future<void> tap(String name) async {
        final f = find.text(name).last;
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tester.pumpAndSettle();
      await tap('Create savings');
      await tester.enterText(find.byType(TextField).first, 'Emergency');
      await tap('Save');
      expect(store.goal!.target, isNull);
      await tap('Emergency');
      expect(find.text('No activity yet'), findsOneWidget);
      await tap('Add money');
      expect(find.text('From account'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap('Delete');
      await tap('Cancel');
      expect(store.goal, isNotNull);
      await tap('Delete');
      await tap('Delete goal');
      expect(store.goal, isNull);
      await tester.pumpAndSettle();
      await tap('Accounts');
      await tap('Cash');
      expect(find.text('Opening balance'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
