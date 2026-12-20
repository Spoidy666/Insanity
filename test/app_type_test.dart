import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/Settings/font_size.dart';
import 'package:spring_autumn/Theme/theme.dart';
import 'package:spring_autumn/Widgets/Cards/transaction_tile.dart';

void main() {
  test('Font preference persists and scales system text', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final font = FontSizeCubit(prefs);
    addTearDown(font.close);
    expect(font.state, 100);
    await font.save(115);
    final restored = FontSizeCubit(prefs);
    addTearDown(restored.close);
    expect(restored.state, 115);
    expect(
      AppTextScaler(
        const TextScaler.linear(1.5),
        restored.state / 100,
      ).scale(20),
      closeTo(34.5, .001),
    );
  });
  testWidgets('Transactions use 15/13 text and an 82 pixel default row', (
    tester,
  ) async {
    for (final scale in [1.0, 1.2]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: darkmode,
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(
                size: const Size(360, 760),
                textScaler: TextScaler.linear(scale),
              ),
              child: SizedBox(
                width: 360,
                child: Column(
                  children: [
                    TransactionTile(
                      transaction: const {
                        'title': 'A long transaction name that may wrap',
                        'amount': 123456789.99,
                        'method': 'cash',
                        'transaction_timestamp': 0,
                        'type': 'expense',
                      },
                      categoryName: 'Other',
                      formatter: NumberFormat.currency(symbol: 'Rs'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final tile = tester.widget<ListTile>(find.byType(ListTile));
      expect(tile.titleTextStyle?.fontSize, 15);
      expect(tile.subtitleTextStyle?.fontSize, 13);
      if (scale == 1) {
        expect(tester.getSize(find.byType(TransactionTile)).height, 82);
      }
      expect(tester.takeException(), isNull);
    }
  });
}
