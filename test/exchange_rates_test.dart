import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/currency/exchange_rates.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Settings/security_page.dart';
import 'package:spring_autumn/Pages/converter_page.dart';
import 'package:spring_autumn/Widgets/currency_picker.dart';
import 'package:spring_autumn/Theme/theme.dart';

const sample = [
  {'base': 'USD', 'quote': 'INR', 'rate': 80, 'date': '2026-01-02'},
  {'base': 'USD', 'quote': 'EUR', 'rate': 0.8, 'date': '2026-01-01'},
  {'base': 'USD', 'quote': 'JPY', 'rate': 150, 'date': '2026-01-02'},
];

class _Request implements RateRequest {
  _Request(this.reply);
  final Future<List<dynamic>> reply;
  bool closed = false;
  @override
  Future<List<dynamic>> fetch() => reply;
  @override
  void close() => closed = true;
}

void main() {
  test('Pasted grouped amounts preserve their magnitude', () {
    const formatter = ConversionAmountFormatter();
    for (final pair in {
      '1,000': '1000',
      '1,23,456.70': '123456.70',
      '1,234,567': '1234567',
      '12,50': '12.50',
    }.entries) {
      expect(
        formatter
            .formatEditUpdate(
              TextEditingValue.empty,
              TextEditingValue(text: pair.key),
            )
            .text,
        pair.value,
      );
    }
  });
  late ExchangeRates rates;
  late Future<List<dynamic>> Function() reply;
  late List<_Request> requests;
  var now = DateTime(2026, 1, 2);
  ExchangeRates create() => ExchangeRates(
    clock: () => now,
    request: () {
      final r = _Request(reply());
      requests.add(r);
      return r;
    },
  );
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 1, 2);
    reply = () async => sample;
    requests = [];
    rates = create();
  });
  tearDown(() => rates.dispose());
  test('USD cross rates, precision, missing quotes and cache round trip', () {
    final table = RateBook.decode(RateBook(now, sample).encode());
    expect(table.rate('INR', 'EUR'), closeTo(.01, 1e-9));
    expect(table.rate('JPY', 'USD'), closeTo(1 / 150, 1e-9));
    expect(table.rate('USD', 'AED'), isNull);
    expect(table.date('EUR'), '2026-01-01');
    expect(
      () => RateBook(now, [
        ...sample,
        {'base': 'USD', 'quote': 'AED', 'rate': -8, 'date': '2026-01-02'},
      ]),
      throwsFormatException,
    );
  });
  test('No network without both consent and a visible converter', () async {
    await rates.enter();
    await rates.refresh();
    rates.leave();
    await rates.setAllowed(true);
    await rates.refresh();
    expect(requests, isEmpty);
    await rates.enter();
    expect(requests.single.closed, isTrue);
    rates.leave();
    await rates.refresh();
    expect(requests, hasLength(1));
    await rates.setAllowed(false);
    await rates.enter();
    expect(rates.book!.rate('USD', 'INR'), 80);
    expect(requests, hasLength(1));
  });
  test(
    'Daily cache persists with consent and favourites. Failed updates preserve it.',
    () async {
      await rates.load();
      await rates.setAllowed(true);
      await rates.togglePair('USD', 'INR');
      await rates.enter();
      rates.dispose();
      rates = create();
      now = now.add(const Duration(hours: 23));
      await rates.enter();
      expect(rates.pairs, contains('USD/INR'));
      expect(requests, hasLength(1));
      await rates.refresh();
      expect(requests, hasLength(2));
      now = now.add(const Duration(hours: 24));
      reply = () async => sample.take(2).toList();
      await rates.enter();
      expect(requests, hasLength(3));
      expect(rates.error, isNotNull);
      expect(rates.book!.rate('USD', 'JPY'), 150);
      reply = () async => throw TimeoutException('offline');
      await rates.refresh();
      expect(rates.book!.rate('USD', 'INR'), 80);
      await rates.setAllowed(false);
      rates.dispose();
      rates = create();
      await rates.enter();
      expect(rates.allowed, isFalse);
      expect(rates.book!.rate('USD', 'JPY'), 150);
      expect(requests, hasLength(4));
    },
  );
  test(
    'Leaving or revoking cancels in-flight downloads and ignores late results',
    () async {
      await rates.load();
      await rates.setAllowed(true);
      for (final revoke in [false, true]) {
        final pending = Completer<List<dynamic>>();
        reply = () => pending.future;
        final first = rates.enter();
        await Future<void>.delayed(Duration.zero);
        await rates.refresh();
        expect(requests, hasLength(revoke ? 2 : 1));
        if (revoke) {
          await rates.setAllowed(false);
        } else {
          rates.leave();
        }
        expect(requests.last.closed, isTrue);
        pending.complete(sample);
        await first;
        expect(rates.book, isNull);
      }
    },
  );
  testWidgets('Security requires explicit confirmation and never fetches', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SecurityPage(rates: rates)),
      ),
    );
    await t.pumpAndSettle();
    for (final action in ['Keep offline', 'Allow access']) {
      await t.tap(find.text('Internet access'));
      await t.pumpAndSettle();
      await t.tap(find.text(action));
      await t.pumpAndSettle();
      expect(rates.allowed, action == 'Allow access');
    }
    expect(requests, isEmpty);
    await t.tap(find.text('Internet access'));
    await t.pumpAndSettle();
    expect(rates.allowed, isFalse);
  });
  Widget converter(bool active) => BlocProvider(
    create: (_) => CurrencyCubit(),
    child: MaterialApp(
      home: Scaffold(
        body: TickerMode(
          enabled: active,
          child: ConverterPage(rates: rates, openSecurity: () {}),
        ),
      ),
    ),
  );
  testWidgets('Backgrounding cancels the request and ignores its response', (
    t,
  ) async {
    await rates.load();
    await rates.setAllowed(true);
    final pending = Completer<List<dynamic>>();
    reply = () => pending.future;
    await t.pumpWidget(converter(true));
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(requests.single.closed, isTrue);
    pending.complete(sample);
    await t.pump();
    expect(rates.book, isNull);
    await rates.setAllowed(false);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(requests, hasLength(1));
    expect(find.text('Internet access is off'), findsOneWidget);
  });
  testWidgets(
    'Hidden overlays do not download and leaving cancels a download',
    (t) async {
      await rates.load();
      await rates.setAllowed(true);
      final pending = Completer<List<dynamic>>();
      reply = () => pending.future;
      await t.pumpWidget(converter(false));
      await t.pump();
      expect(requests, isEmpty);
      await t.pumpWidget(converter(true));
      await t.pump();
      expect(requests.single.closed, isFalse);
      await t.pumpWidget(converter(false));
      expect(requests.single.closed, isTrue);
      pending.complete(sample);
      await t.pump();
      expect(rates.book, isNull);
    },
  );
  testWidgets(
    'Compact converter searches, swaps, converts locally and saves a pair',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await rates.load();
      await rates.setAllowed(true);
      await t.pumpWidget(converter(true));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '160');
      await t.pump();
      expect(find.text('2.00'), findsOneWidget);
      await t.tap(find.byTooltip('Swap currencies'));
      await t.pumpAndSettle();
      expect(find.text('12,800.00'), findsOneWidget);
      await t.tap(find.text('Indian rupee'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'yen');
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(CurrencyPicker),
          matching: find.text('Japanese yen'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('24,000'), findsOneWidget);
      await t.ensureVisible(find.byTooltip('Save favourite'));
      await t.tap(find.byTooltip('Save favourite'));
      await t.pumpAndSettle();
      expect(rates.pairs, contains('USD/JPY'));
      expect(requests, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Table follows Settings independently and restores favourites and visibility',
    (t) async {
      await rates.load();
      await rates.setAllowed(true);
      await t.pumpWidget(converter(true));
      await t.pumpAndSettle();
      final currency = t
          .element(find.byType(ConverterPage))
          .read<CurrencyCubit>();
      await currency.changeCurrency(AppCurrency.eur);
      await t.pumpAndSettle();
      expect(find.text('Rates for 1 EUR'), findsOneWidget);
      expect(find.byKey(const ValueKey('rate-EUR-EUR')), findsNothing);
      for (final c in AppCurrency.values.where((v) => v != AppCurrency.eur)) {
        expect(find.byKey(ValueKey('rate-EUR-${c.code}')), findsOneWidget);
      }
      expect(find.text('100.00'), findsOneWidget);
      final star = find.byTooltip('Save EUR/USD');
      await t.ensureVisible(star);
      await t.pumpAndSettle();
      await t.tap(star);
      await t.pumpAndSettle();
      expect(rates.pairs, contains('EUR/USD'));
      final row = find.byKey(const ValueKey('rate-EUR-JPY'));
      await t.ensureVisible(row);
      await t.pumpAndSettle();
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.text('1 EUR = 187.5 JPY'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('EUR to USD'));
      await t.pumpAndSettle();
      expect(find.text('1 EUR = 1.25 USD'), findsOneWidget);
      final heading = find.text('Rates for 1 EUR');
      await t.ensureVisible(heading);
      await t.pumpAndSettle();
      await t.tap(heading);
      await t.pumpAndSettle();
      expect(row, findsNothing);
      final restored = create();
      await restored.load();
      expect(restored.pairs, contains('EUR/USD'));
      expect(restored.showTable, isFalse);
      restored.dispose();
      expect(requests, hasLength(1));
    },
  );

  testWidgets(
    'Internet consent actions have readable contrast in neutral and tinted themes',
    (t) async {
      for (final dark in [true, false]) {
        for (final custom in [true, false]) {
          final theme = InsanityTheme.resolve(dark, (
            seed: const Color(0xffe1c129),
            enabled: custom,
            tint: 1.0,
            black: false,
          ));
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(body: SecurityPage(rates: rates)),
            ),
          );
          await t.pumpAndSettle();
          await t.tap(find.text('Internet access'));
          await t.pumpAndSettle();
          for (final action in ['Keep offline', 'Allow access']) {
            final node = t.element(find.text(action));
            final fg = DefaultTextStyle.of(node).style.color!;
            final bg = node.findAncestorWidgetOfExactType<Material>()!.color!;
            final dialog =
                theme.dialogTheme.backgroundColor ??
                theme.colorScheme.surfaceContainerHigh;
            expect(
              contrast(fg, Color.alphaBlend(bg, dialog)),
              greaterThanOrEqualTo(4.5),
              reason: '$action dark=$dark custom=$custom',
            );
          }
          await t.tap(find.text('Keep offline'));
          await t.pumpAndSettle();
        }
      }
    },
  );
}
