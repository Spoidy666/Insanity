import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Settings/sms_entry_page.dart';
import 'package:spring_autumn/Database/sms_store.dart';

void main() {
  test('Only matching bank headers share a prefix group', () {
    expect(smsSenderGroup('JD-KELBNK-S'), '**-KELBNK-S');
    expect(smsSenderGroup('CP-KELBNK-S'), smsSenderGroup('JX-KELBNK-S'));
    expect(smsSenderGroup('CP-KELBNK-T'), isNot(smsSenderGroup('JD-KELBNK-S')));
    for (final s in [
      'CP-KELBNK-P',
      'KELBNK',
      '00-KELBNK-S',
      'AX-BANK',
      '+911234567890',
    ]) {
      expect(smsSenderGroup(s), s);
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Widget host(Widget widget) => BlocProvider(
    create: (_) => CurrencyCubit(),
    child: MaterialApp(home: Scaffold(body: widget)),
  );

  testWidgets(
    'Permission help expands after denial and opens settings only on tap',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      var opens = 0;
      Widget help(bool denied, {bool allowed = false}) => host(
        SingleChildScrollView(
          child: SmsPermissionHelp(
            allowed: allowed,
            denied: denied,
            openSettings: () => opens++,
          ),
        ),
      );
      await t.pumpWidget(help(false));
      expect(find.textContaining('private messages'), findsOneWidget);
      expect(find.text('Open app info'), findsNothing);
      await t.pumpWidget(help(true));
      await t.pumpAndSettle();
      expect(find.textContaining('Allow restricted settings'), findsOneWidget);
      expect(find.textContaining('manually'), findsOneWidget);
      expect(opens, 0);
      await t.ensureVisible(find.text('Open app info'));
      await t.pumpAndSettle();
      await t.tap(find.text('Open app info'));
      expect(opens, 1);
      await t.pumpWidget(help(false, allowed: true));
      await t.pumpAndSettle();
      expect(find.textContaining('private messages'), findsOneWidget);
      expect(find.textContaining('SMS permission is granted'), findsOneWidget);
      expect(find.textContaining('was not granted'), findsNothing);
      final details = find.text('Manage access and restricted settings');
      await t.ensureVisible(details);
      await t.pumpAndSettle();
      await t.tap(details);
      await t.pumpAndSettle();
      expect(find.text('Revoke access'), findsOneWidget);
      expect(find.textContaining('Allow restricted settings'), findsOneWidget);
      expect(opens, 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Merchant reset clears only the draft preferences', (t) async {
    const row = {
      'merchant': 'SWIGGY',
      'title': 'Swiggy Food',
      'category': 'food',
      'review': 1,
      'aliases': 'SWIGGY LTD',
    };
    await t.pumpWidget(
      host(
        const SmsEditor(row: row, mapping: true, categories: {'food': 'Food'}),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Swiggy Food'), findsOneWidget);
    await t.ensureVisible(find.text('Reset to suggestions'));
    await t.tap(find.text('Reset to suggestions'));
    await t.pumpAndSettle();
    expect(find.text('Swiggy Food'), findsNothing);
    expect(find.text('Suggested category'), findsOneWidget);
    expect(row['title'], 'Swiggy Food');
  });

  testWidgets('Review shows matches and prevents unconverted foreign amounts', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      host(
        const SmsEditor(
          mapping: false,
          categories: {'food': 'Food'},
          row: {
            'sender': 'XX-BANK',
            'suffix': '1234',
            'reference': '123456',
            'currency': 'USD',
            'title': 'Swiggy',
            'amount': 42,
            'cents': 4200,
            'method': 'upi',
            'account': 'default-bank',
            'category': 'food',
            'reason': 'Currency differs',
            'type': 'expense',
            'at': 1735000000000,
          },
          matches: [
            {'kind': 'recurring', 'title': 'Lunch', 'due': '2024-12-24'},
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('Different currency'), findsOneWidget);
    expect(find.textContaining('Recurring'), findsOneWidget);
    expect(
      t.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      isEmpty,
    );
    await t.ensureVisible(find.text('Approve and record'));
    await t.pumpAndSettle();
    await t.tap(find.text('Approve and record'));
    await t.pumpAndSettle();
    expect(find.textContaining('Check the title'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Link form shows last four digits and requires an account', (
    t,
  ) async {
    await t.pumpWidget(
      host(const SmsLinkSheet(row: {'sender': 'AX-BANK', 'suffix': '1234'})),
    );
    await t.pumpAndSettle();
    expect(find.text('AX-BANK'), findsOneWidget);
    expect(find.text('1234'), findsOneWidget);
    await t.tap(find.text('Link account'));
    await t.pumpAndSettle();
    expect(find.text('Link bank account'), findsOneWidget);
  });
}
