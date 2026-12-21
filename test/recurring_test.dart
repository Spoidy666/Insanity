import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Pages/recurring_page.dart';
import 'package:spring_autumn/Bloc/recurring.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_autumn/Database/recurring_store.dart';

void main() {
  testWidgets('Recurring opens and reloads when schedules change', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var reads = 0;
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => CurrencyCubit(),
        child: MaterialApp(
          home: RecurringPage(
            loadEntries: () async {
              reads++;
              return [
                [
                  if (reads > 1)
                    {
                      'title': 'Rent',
                      'id': 'rent',
                      'type': 'expense',
                      'state': 'pending',
                      'due': '2026-12-01',
                      'actual': 12000,
                      'accountName': 'Cash',
                    },
                ],
                [],
              ];
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('New recurring entry'), findsOneWidget);
    scheduleRevision.value++;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Rent'), findsOneWidget);
    expect(reads, 2);
    await tester.tap(find.text('Rent'));
    await tester.pumpAndSettle();
    expect(find.text('Change this amount only'), findsOneWidget);
    expect(find.text('Edit schedule'), findsOneWidget);
    await tester.tap(find.text('Delete schedule'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Recorded transactions will stay'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Rent'), findsOneWidget);
  });
  testWidgets('Schedule editing keeps the series amount and next date', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NewScheduleSheet(
            {'a': 'Rent'},
            schedule: {
              'title': 'Lease',
              'amount': 120025,
              'actual': 10,
              'type': 'expense',
              'method': 'upi',
              'account': 'default-bank',
              'category': 'a',
              'unit': 'month',
              'step': 1,
              'automatic': 0,
              'start': '2026-01-31',
              'cursor': 1,
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lease'), findsOneWidget);
    expect(find.text('1200.25'), findsOneWidget);
    expect(find.text('UPI'), findsOneWidget);
    expect(find.text('28 Feb 2026'), findsOneWidget);
  });
  test(
    'Only the latest missed entry and next reminder in range are notified',
    () {
      final timeline = [
        for (int n = 1; n <= 4; n++)
          {
            'id': 'rent',
            'due': iso(DateTime(2026, 3, n)),
            'state': n < 3 ? 'pending' : 'upcoming',
          },
      ];
      final today = DateTime(2026, 3, 2);
      expect(remindersDue(timeline, today, 0).single['due'], '2026-03-02');
      expect(remindersDue(timeline, today, 1).map((r) => r['due']), [
        '2026-03-02',
        '2026-03-03',
      ]);
    },
  );
  testWidgets(
    'Schedule form defaults to review and rejects an invalid interval',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: NewScheduleSheet({'a': 'Rent'})),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Review each entry'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '0');
      await tester.ensureVisible(find.text('Save schedule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save schedule'));
      await tester.pumpAndSettle();
      expect(find.textContaining('interval between'), findsOneWidget);
    },
  );

  test('End-of-month schedules retain their original anchor', () {
    final start = DateTime(2024, 1, 31);
    expect(dueDate(start, 'month', 1, 1), DateTime(2024, 2, 29));
    expect(dueDate(start, 'month', 1, 2), DateTime(2024, 3, 31));
    expect(dueDate(start, 'month', 3, 1), DateTime(2024, 4, 30));
    expect(dueDate(DateTime(2024, 2, 29), 'year', 1, 4), DateTime(2028, 2, 29));
  });
  test('Custom day and week intervals cross years', () {
    final start = DateTime(2026, 12, 30);
    expect(dueDate(start, 'week', 2, 1), DateTime(2027, 1, 13));
    expect(dueDate(start, 'day', 3, 1), DateTime(2027, 1, 2));
  });
  test('Recurring amounts are exact to a hundredth', () {
    expect(parseMoney('19.9'), 1990);
    expect(parseMoney('0.01'), 1);
    for (final s in ['-3', 'NaN', '1.001', '1e2', '']) {
      expect(parseMoney(s), isNull);
    }
  });
}
