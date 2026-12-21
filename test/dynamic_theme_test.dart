import 'package:spring_autumn/Widgets/Transaction/ledger_filter_button.dart';
import 'package:spring_autumn/Widgets/Transaction/transaction_details_dialog.dart';
import 'package:spring_autumn/Pages/loans_page.dart';
import 'package:spring_autumn/Model/loan.dart';
import 'package:spring_autumn/Pages/visual_representation_page.dart';
import 'package:spring_autumn/Widgets/Graphs/graph_layout.dart';
import 'package:spring_autumn/Database/graph_report.dart';
import 'package:spring_autumn/Bloc/savings_cubit.dart';
import 'package:spring_autumn/Database/savings_store.dart';
import 'package:spring_autumn/Model/savings.dart';
import 'package:spring_autumn/Widgets/Graphs/pie_chart.dart';
import 'package:spring_autumn/Widgets/Graphs/bar_graph.dart';
import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Bloc/Settings/font_size.dart';
import 'package:spring_autumn/Bloc/profile/profile_cubit.dart';
import 'package:spring_autumn/main.dart' as app;
import 'package:spring_autumn/Model/transaction_model.dart' as model;
import 'package:iconsax/iconsax.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/theme_state.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_state.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Pages/main_page.dart';
import 'package:spring_autumn/Pages/savings_page.dart';
import 'package:spring_autumn/Pages/home_page.dart';
import 'package:spring_autumn/Theme/theme.dart';

import 'package:spring_autumn/Database/ledger_queries.dart';

class _Savings extends Fake implements SavingsStore {
  @override
  Future<Overview> overview() async => Overview(
    [const Account(cashId, 'Cash', 'cash', AccountKind.cash, 258000, 8000, 0)],
    [
      Goal(
        id: 'g',
        name: 'Bike',
        icon: 'bike',
        start: DateTime(2026),
        saved: 8000,
      ),
    ],
    {'g/default-cash': 8000},
    {},
    DateTime.now(),
  );
  @override
  Future<List<RowData>> history(
    String id, {
    required bool goal,
    RowData? after,
  }) async => [];
}

class _SampleQueries implements LedgerQueries {
  @override
  Future<MonthSummary> summary(Scope scope) async => (
    income: 4500.0,
    expense: 1920.0,
    largest: 850.0,
    days: {19: -120.0, 18: 4500.0, 17: -850.0, 16: -300.0, 15: -650.0},
  );
  @override
  Future<List<TxRow>> rows(Scope scope, Cursor? after, int limit) async {
    final titles = ['Coffee', 'Freelance', 'Groceries', 'Metro pass', 'Books'];
    return [
      for (var i = 0; i < titles.length; i++)
        <String, Object?>{
          'id': '$i',
          'title': titles[i],
          'amount': [120, 4500, 850, 300, 650][i],
          'method': 'cash',
          'category_id': 'test',
          'type': i == 1 ? 'income' : 'expense',
          'transaction_timestamp': DateTime(
            2026,
            12,
            19 - i,
          ).millisecondsSinceEpoch,
        },
    ].where(scope.includes).toList();
  }

  @override
  Future<int> count(Scope scope) async => (await rows(scope, null, 25)).length;
  @override
  Future<double> net(Scope scope) async => 2580;
  @override
  Future<Map<String, double>> categories(Scope scope) async => {'test': 1920};
  @override
  Future<Map<int, double>> series(Scope scope) async => {1: 1920};
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Transactions extends TransactionBloc {
  _Transactions() : super(queries: _SampleQueries()) {
    emit(
      TransactionLoaded(
        (cash: 2580.0, card: 0.0, upi: 0.0, income: 4500.0, expense: 1920.0),
        {'test': 'Misc'},
      ),
    );
  }
}

void main() {
  testWidgets('Select categories and payment methods together and clear them', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var filter = const LedgerFilter();
    await t.pumpWidget(
      BlocProvider<TransactionBloc>(
        create: (_) => _Transactions(),
        child: MaterialApp(
          theme: darkmode,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, refresh) => LedgerFilterButton(
                value: filter,
                onChanged: (v) => refresh(() => filter = v),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap(find.byTooltip('Filters'));
    await tap(find.text('Misc'));
    await tap(find.text('UPI'));
    await tap(find.text('Cash'));
    await tap(find.text('Apply filters'));
    expect(filter.count, 3);
    final scope = scopeFor(
      'expense',
      model.DateFilter(DateTime(2026, 3), model.DateFilterMode.month),
      advanced: filter,
      search: 'coffee',
    );
    final row = {
      'category_id': 'test',
      'method': 'cash',
      'notes': 'Coffee',
      'type': 'expense',
      'transaction_timestamp': DateTime(2026, 3, 2).millisecondsSinceEpoch,
    };
    expect(scope.includes(row), isTrue);
    expect(scope.includes({...row, 'method': 'upi'}), isTrue);
    expect(scope.includes({...row, 'method': 'card'}), isFalse);
    expect(scope.includes({...row, 'category_id': 'other'}), isFalse);
    expect(scope.includes({...row, 'notes': 'other'}), isFalse);
    expect(scope.includes({...row, 'transaction_timestamp': 0}), isFalse);
    await tap(find.byTooltip('Filters'));
    await tap(find.text('Clear all'));
    await tap(find.text('Apply filters'));
    expect(filter.count, 0);
    await tap(find.byTooltip('Filters'));
    await tap(find.text('Misc'));
    await tap(find.text('Cash'));
    await tap(find.text('Apply filters'));
    expect(filter.count, 2);
    await t.longPress(find.byTooltip('Filters'));
    await t.pumpAndSettle();
    expect(filter.count, 0);
    expect(find.text('Apply filters'), findsNothing);
  });
  testWidgets('Only linked transactions replace Edit with Debts & Loans', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final tx = model.TransactionModel(
      id: 'a',
      title: 'Travel',
      categoryId: 'test',
      amount: 100,
      type: model.Type.expense,
      method: model.Method.cash,
      transactionTimestamp: 0,
      createdAt: 0,
    );
    await t.pumpWidget(
      BlocProvider(
        create: (_) => CurrencyCubit(),
        child: MaterialApp(
          theme: darkmode,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  for (final key in ['normal', 'linked'])
                    TextButton(
                      onPressed: () => showTransactionDetailsDialog(
                        context,
                        transaction: tx,
                        categoryName: 'Travel',
                        agreement: key == 'linked' ? 'a' : null,
                      ),
                      child: Text(key),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final key in ['normal', 'linked']) {
      await t.tap(find.text(key));
      await t.pumpAndSettle();
      expect(
        find.text('Edit'),
        key == 'normal' ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Debts & Loans'),
        key == 'linked' ? findsOneWidget : findsNothing,
      );
      await t.tap(find.text('Close'));
      await t.pumpAndSettle();
    }
  });

  for (final lent in [true, false]) {
    testWidgets(
      'Agreement activity and additional advance at phone width, lent=$lent',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.binding.setSurfaceSize(const Size(360, 760));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final type = lent ? 'expense' : 'income';
        RowData entry(String id, int day, String direction) => {
          'id': id,
          'title': id,
          'amount': day == 1 ? 1000 : 200,
          'type': direction,
          'transaction_timestamp': DateTime(
            2025,
            3,
            day,
          ).millisecondsSinceEpoch,
          'method': 'cash',
          'account_id': cashId,
        };
        final loan = Loan(
          {
            ...entry('Travel', 1, type),
            'person': 'p',
            'name': 'Alex',
            'bank': lent ? 0 : 1,
            'fee': 0,
            'rate': 'free',
          },
          [
            entry('Partial', 2, lent ? 'income' : 'expense'),
            entry('Extra', 3, type),
          ],
        );
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<TransactionBloc>(create: (_) => _Transactions()),
              BlocProvider(create: (_) => CurrencyCubit()),
            ],
            child: MaterialApp(
              theme: darkmode,
              home: LoansPage(load: () async => [loan]),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (!lent) expect(find.textContaining('Bank loan'), findsOneWidget);
        await tester.ensureVisible(find.text('Travel').first);
        await tester.tap(find.text('Travel').first);
        await tester.pumpAndSettle();
        expect(find.text('Record repayment'), findsOneWidget);
        expect(find.textContaining('Balance after'), findsNWidgets(3));
        expect(find.text(lent ? 'Lend more' : 'Borrow more'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Graphs switch sections, inspect values and remember hidden charts',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final prefs = await SharedPreferences.getInstance();
      final options = CustomizationCubit(prefs);
      addTearDown(options.close);
      final data = GraphReport(null, opening: 1200);
      for (int i = 0; i < 12; i++) {
        final k = 2026 * 12 + i;
        data.income[k] = 4000 + i * 200;
        data.expenses[k] = i == 3 ? 6200 : 2000 + i * 80;
        data.savings[k] = i == 2 ? -50 : 200;
      }
      data.goals.add((name: 'Trip', held: 200, target: 400));
      data.methods['UPI'] = 450;
      data.categories['test'] = data.expenses;
      data.expenseAccounts['Bank'] = 450;
      data.incomeAccounts['Bank'] = 4200;
      data.recurrence['Recurring'] = 450;
      await t.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: options),
            BlocProvider<TransactionBloc>(create: (_) => _Transactions()),
            BlocProvider(create: (_) => CurrencyCubit()),
          ],
          child: MaterialApp(
            theme: darkmode,
            home: VisualRepresentationPage(load: (_) async => data),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Income vs expenses'), findsOneWidget);
      await t.tap(find.text('Monthly values').first);
      await t.pumpAndSettle();
      expect(find.text('November 2026'), findsWidgets);
      await t.tap(find.text('November 2026').last);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Arrange graphs'));
      await t.pumpAndSettle();
      await t.tap(find.text('Income vs expenses').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
      expect(find.text('Income vs expenses'), findsNothing);
      expect(
        GraphLayout(
          Customization.load(prefs)[Option.graphLayout] as String,
        ).visible(GraphTab.overview),
        isNot(contains(GraphKind.comparison)),
      );
      for (final label in ['Income', 'Expenses', 'Savings']) {
        await t.tap(
          find.descendant(of: find.byType(TabBar), matching: find.text(label)),
        );
        await t.pumpAndSettle();
        for (int i = 0; i < (label == 'Expenses' ? 10 : 4); i++) {
          await t.drag(
            find.byType(ListView).hitTestable().first,
            const Offset(0, -290),
          );
          await t.pumpAndSettle();
        }
        expect(
          find.text(switch (label) {
            'Income' => 'By account',
            'Expenses' => 'Recurring vs other',
            _ => 'Goal progress',
          }),
          findsOneWidget,
        );
      }
    },
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    Future<void> font(String name, String path) async {
      final bytes = File(path).readAsBytesSync();
      await (FontLoader(
        name,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }

    await font('Quicksand', 'fonts/Quicksand-VariableFont_wght.ttf');
  });
  test(
    'Extreme and vivid seeds keep text readable and surfaces in their mode',
    () {
      for (final dark in [false, true]) {
        for (final seed in [
          Colors.black,
          Colors.white,
          Colors.grey,
          for (int h = 0; h < 360; h += 10)
            HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor(),
        ]) {
          for (final tint in [0.0, .68, 1.0]) {
            final palette = (
              seed: seed,
              enabled: true,
              tint: tint,
              black: false,
            );
            final c = InsanityTheme.colors(dark, palette);
            for (final bg in [
              c.surface,
              c.surfaceContainerLow,
              c.surfaceContainer,
              c.surfaceContainerHigh,
              c.surfaceContainerHighest,
            ]) {
              expect(
                bg.computeLuminance(),
                dark ? lessThan(.13) : greaterThan(.48),
              );
              expect(contrast(c.tertiary, bg), greaterThanOrEqualTo(4.5));
              expect(contrast(c.onSurface, bg), greaterThanOrEqualTo(4.5));
            }
            for (final pair in [
              (c.primary, c.onPrimary),
              (c.secondary, c.onSecondary),
              (c.income, c.surfaceContainer),
              (c.expense, c.surfaceContainer),
              (c.tileDebt, c.surfaceContainer),
              (c.tileGain, c.surfaceContainer),
              (c.tertiary, c.drawerTitleBackground),
              (c.fieldHint, c.surface),
            ]) {
              expect(
                contrast(pair.$1, pair.$2),
                greaterThanOrEqualTo(4.5),
                reason: '$palette $dark $pair',
              );
            }
          }
        }
      }
    },
  );
  test(
    'Launch reads legacy settings synchronously and independent palettes survive restart',
    () async {
      SharedPreferences.setMockInitialValues({
        'isDarkMode': true,
        'useAccent': true,
        'accentColor': 0xff2196f3,
      });
      final prefs = await SharedPreferences.getInstance();
      final bloc = ThemeBloc(preferences: prefs);
      expect(bloc.state.themeData.brightness, Brightness.dark);
      expect(bloc.state.linked, true);
      final original = bloc.state.light;
      const dark = (
        seed: Color(0xff7864ee),
        enabled: true,
        tint: .9,
        black: true,
      );
      bloc.add(const ApplyPalette(dark, false));
      await bloc.stream.first;
      bloc.add(ToggleTheme());
      await bloc.stream.first;
      await bloc.close();
      final restored = ThemeState.read(prefs);
      expect(restored.isDark, false);
      expect(restored.current.seed, original.seed);
      expect(restored.dark, dark);
      expect(restored.linked, false);
      expect(
        InsanityTheme.resolve(true, dark).scaffoldBackgroundColor,
        Colors.black,
      );
      expect(restored.themeData, same(restored.themeData));
    },
  );
  Future<void> openApp(WidgetTester tester, {bool savings = false}) async {
    SharedPreferences.setMockInitialValues({});
    app.defaultMethod = model.Method.cash;
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => ThemeBloc(preferences: prefs)),
          BlocProvider<TransactionBloc>(create: (_) => _Transactions()),
          BlocProvider(create: (_) => CurrencyCubit()),
          if (savings)
            BlocProvider(
              create: (ctx) =>
                  SavingsCubit(_Savings(), ctx.read<TransactionBloc>()),
            ),
          BlocProvider(create: (_) => ProfileCubit()),
          BlocProvider(create: (_) => FontSizeCubit(prefs)),
          BlocProvider(create: (_) => CustomizationCubit(prefs)),
        ],
        child: MaterialApp(theme: darkmode, home: const MainPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Wallet and Expenses include an expandable line chart', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openApp(tester);
    for (final tab in ['Expenses', 'Wallet']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CategoryDonut).hitTestable(),
        const Offset(-300, 0),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CategoryBars).hitTestable(),
        const Offset(-300, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Expand trend').hitTestable());
      await tester.pumpAndSettle();
      expect(
        find.text(tab == 'Wallet' ? 'Income' : 'Expenses').hitTestable(),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    'Ledger charts, category drill down and app bar search stay scoped',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await openApp(tester);
      await tester.tap(find.text('Expenses').last);
      await tester.pumpAndSettle();
      final donut = find.byType(CategoryDonut);
      expect(donut, findsOneWidget);
      expect(find.text('100.0%'), findsNothing);
      await tester.tapAt(tester.getCenter(donut) + const Offset(82, 0));
      await tester.pumpAndSettle();
      expect(find.text('100.0%'), findsOneWidget);
      await tester.drag(donut, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryBars), findsOneWidget);
      await tester.tap(find.text('View breakdown'));
      await tester.pumpAndSettle();
      expect(find.text('Expenses by category'), findsOneWidget);
      await tester.tap(find.text('100.0%').last);
      await tester.pumpAndSettle();
      expect(find.text('Books').hitTestable(), findsOneWidget);
      expect(find.text('Freelance'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Search transactions'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byTooltip('Close search'),
          matching: find.byIcon(Iconsax.arrow_left_2),
        ),
        findsOneWidget,
      );
      expect(find.text('View breakdown'), findsNothing);
      await tester.enterText(find.byType(TextField), 'misc');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('4 results'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'free');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('0 results'), findsOneWidget);
      await tester.tap(find.byTooltip('Close search'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(CategoryBars), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('View breakdown'), findsOneWidget);
      expect(find.byType(CategoryBars), findsOneWidget);
      await tester.tap(find.text('Wallet').last);
      await tester.pumpAndSettle();
      expect(find.text('Freelance'), findsOneWidget);
      expect(find.text('Coffee'), findsNothing);
    },
  );
  testWidgets(
    'Goal slides inside the main bars and Accounts opens from details',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(340, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await openApp(tester, savings: true);
      expect(find.text('Available balance'), findsOneWidget);
      expect(find.text('In savings'), findsOneWidget);
      await tester.tap(find.text('Savings').last);
      await tester.pumpAndSettle();
      final nav = tester.getCenter(find.text('Home').last);
      await tester.tap(find.text('Bike'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(tester.getCenter(find.text('Home').last), nav);
      await tester.pumpAndSettle();
      expect(find.text('Savings details'), findsOneWidget);
      expect(find.text('Add money'), findsOneWidget);
      await tester.tap(find.text('Accounts').last);
      await tester.pumpAndSettle();
      expect(find.text('Total across accounts'), findsOneWidget);
      await tester.tap(find.text('Cash').last);
      await tester.pumpAndSettle();
      expect(find.text('Savings allocation'), findsOneWidget);
      await tester.tap(find.text('Bike'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Account activity'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  testWidgets('Accounts carries an opaque background during its slide', (
    tester,
  ) async {
    await openApp(tester, savings: true);
    await tester.tap(find.text('Accounts').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final accounts = find.byType(AccountsPage);
    final x = tester.getTopLeft(accounts).dx;
    expect(x, greaterThan(0));
    expect(x, lessThan(tester.getSize(accounts).width));
    final surface = find.byWidgetPredicate(
      (w) => w is Scaffold && w.body is AccountsPage,
    );
    expect(tester.getRect(surface), tester.getRect(accounts));
    final color =
        tester.widget<Scaffold>(surface).backgroundColor ??
        Theme.of(tester.element(surface)).scaffoldBackgroundColor;
    expect(color.a, 1);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(accounts).dx, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('Home expansion survives tab reversal and settings navigation', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.text('Remaining Balance'));
    await tester.pumpAndSettle();
    expect(find.text('UPI').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Expenses').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    expect(find.text('Coffee'), findsOneWidget);
    await tester.tap(find.byIcon(Iconsax.setting_24).last);
    await tester.pumpAndSettle();
    expect(find.text('Personal Information'), findsOneWidget);
    await tester.ensureVisible(find.text('Customization'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customization'));
    await tester.pumpAndSettle();
    expect(find.text('Font size'), findsOneWidget);
    await tester.drag(find.text('Font size'), const Offset(0, -325));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Transaction tiles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transaction tiles'));
    await tester.pumpAndSettle();
    expect(find.text('Live preview'), findsOneWidget);
    for (int i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('back')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Personal Information'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(find.text('UPI').hitTestable(), findsOneWidget);
  });
  testWidgets(
    'Home background and transaction cards stay dark during accent changes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 810);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'isDarkMode': true,
        'useAccent': true,
        'accentColor': 0xff7864ee,
        'app_currency': 'usd',
      });
      final prefs = await SharedPreferences.getInstance();
      final bloc = ThemeBloc(preferences: prefs);
      addTearDown(bloc.close);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: bloc),
              BlocProvider<TransactionBloc>(create: (_) => _Transactions()),
              BlocProvider(create: (_) => CurrencyCubit()),
            ],
            child: BlocBuilder<ThemeBloc, ThemeState>(
              builder: (_, state) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: state.themeData,
                home: const MainPage(),
              ),
            ),
          ),
        ),
      );
      void verifyDark() {
        final theme = Theme.of(tester.element(find.byType(HomePage)));
        expect(theme.brightness, Brightness.dark);
        expect(theme.scaffoldBackgroundColor.computeLuminance(), lessThan(.08));
        for (final card in tester.widgetList<Card>(find.byType(Card))) {
          expect(card.color!.computeLuminance(), lessThan(.13));
        }
      }

      verifyDark();
      await tester.pumpAndSettle();
      expect(find.text('Coffee'), findsOneWidget);
      expect(find.byType(Card), findsWidgets);
      verifyDark();
      // Sample the outer gutter, which remains bare even with daily groups.
      // A nested white Material can hide a correctly themed Scaffold.
      Future<void> verifyCanvas() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final expected = Theme.of(
          tester.element(find.byType(HomePage)),
        ).scaffoldBackgroundColor;
        final actual = await tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            final offset = (image.width * 680 + 4) * 4;
            return Color.fromARGB(
              255,
              bytes.getUint8(offset),
              bytes.getUint8(offset + 1),
              bytes.getUint8(offset + 2),
            );
          } finally {
            image.dispose();
          }
        });
        expect(actual!.toARGB32(), expected.toARGB32());
      }

      await verifyCanvas();
      bloc.add(const ChangeAccentColor(Color(0xff18b69f)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      verifyDark();
      await tester.pumpAndSettle();
      verifyDark();
      await verifyCanvas();
      bloc.add(ToggleTheme());
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(HomePage))).brightness,
        Brightness.light,
      );
      await verifyCanvas();
    },
  );
}
