import 'package:flutter/material.dart';
import 'package:spring_autumn/Widgets/default_payment_method.dart';
import 'package:spring_autumn/Database/database_helper.dart'
    show activeAccounts;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/Settings/payment_preferences.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Widgets/Custom/custom_bottom_navbar.dart';

void main() {
  testWidgets('Payment defaults save different UPI and card rules', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    payments.load(prefs);
    final previous = activeAccounts;
    addTearDown(() {
      activeAccounts = previous;
    });
    activeAccounts = {...previous, 'bank1': 'SBI'};
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: PaymentDefaultsSheet())),
    );
    await t.tap(find.text('Unassigned bank').first);
    await t.pumpAndSettle();
    await t.tap(find.text('SBI'));
    await t.pumpAndSettle();
    await t.tap(find.text('Unassigned bank'));
    await t.pumpAndSettle();
    await t.tap(find.text('Always ask'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Save'));
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(payments.selected(Method.upi, activeAccounts), 'bank1');
    expect(payments.selected(Method.card, activeAccounts), isNull);
  });
  test(
    'Defaults persist, respect overrides and reject inactive accounts',
    () async {
      SharedPreferences.setMockInitialValues({'default_method': 'card'});
      final prefs = await SharedPreferences.getInstance();
      final p = PaymentPreferences()..load(prefs);
      const accounts = {'a': 'SBI', 'b': 'Federal Bank'};
      expect(p.method, Method.card);
      await p.save(
        Method.upi,
        {
          Method.upi: AccountMode.fixed,
          Method.card: AccountMode.last,
          Method.cash: AccountMode.ask,
        },
        {Method.upi: 'a'},
      );
      await p.remember(Method.upi, 'b');
      await p.remember(Method.card, 'b');
      await p.remember(Method.cash, 'a');
      final restored = PaymentPreferences()..load(prefs);
      expect(restored.method, Method.upi);
      expect(restored.selected(Method.upi, accounts), 'a');
      expect(restored.selected(Method.card, accounts), 'b');
      expect(restored.selected(Method.cash, accounts), isNull);
      expect(restored.selected(Method.upi, {'b': 'Bank'}), isNull);
      expect(restored.selected(Method.card, {'a': 'Bank'}), isNull);
    },
  );
  testWidgets('All six destinations work at 320px with large text', (t) async {
    int selected = -1;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 320,
              child: CustomBottomNavBar(
                currentIndex: 0,
                onTap: (i) => selected = i,
              ),
            ),
          ),
        ),
      ),
    );
    for (final item in [
      'Home',
      'Wallet',
      'Expenses',
      'Savings',
      'Recurring',
      'Accounts',
    ].indexed) {
      await t.tap(find.text(item.$2));
      expect(selected, item.$1);
    }
    expect(t.takeException(), isNull);
  });
}
