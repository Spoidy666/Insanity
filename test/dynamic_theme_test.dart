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
import 'package:spring_autumn/Pages/home_page.dart';
import 'package:spring_autumn/Theme/theme.dart';

import 'package:spring_autumn/Database/ledger_queries.dart';

class _SampleQueries implements LedgerQueries {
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
      // Sample an empty area between the last transaction and navigation.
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
            final offset = (image.width * 680 + 30) * 4;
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
