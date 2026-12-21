import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/recurring.dart';
import 'package:spring_autumn/Widgets/sms_review_alerts.dart';

void main() {
  testWidgets(
    'Announce new pending IDs once, keep badges until the last review is resolved',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      var pending = {'a', 'b'};
      var actions = 0;
      Widget host() => MaterialApp(
        home: SmsReviewAlerts(
          pending: () async => pending,
          onReview: () => actions++,
          child: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  Text('Pending ${SmsReviewCount.of(context)}'),
                  const SmsReviewBadge(child: Icon(Icons.settings)),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpWidget(host());
      await t.pumpAndSettle();
      expect(find.text('2 SMS transactions need review'), findsOneWidget);
      expect(find.bySemanticsLabel('2 pending SMS reviews'), findsOneWidget);
      await t.tap(find.text('Review'));
      await t.pumpAndSettle();
      expect(actions, 1);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(host());
      await t.pumpAndSettle();
      expect(find.text('Review'), findsNothing);
      expect(find.text('Pending 2'), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      pending = {'b', 'c'};
      smsRevision.value++;
      await t.pumpAndSettle();
      expect(find.text('Review'), findsNothing);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('Review'), findsOneWidget);
      pending = {'b'};
      smsRevision.value++;
      await t.pumpAndSettle();
      expect(find.text('Pending 1'), findsOneWidget);
      expect(find.text('Review'), findsNothing);
      pending = {};
      smsRevision.value++;
      await t.pumpAndSettle();
      expect(find.text('Pending 0'), findsOneWidget);
      expect(find.bySemanticsLabel('1 pending SMS review'), findsNothing);
      pending = {'d'};
      smsRevision.value++;
      await t.pumpAndSettle();
      expect(find.text('1 SMS transaction needs review'), findsOneWidget);
      await t.pump(const Duration(seconds: 7));
      await t.pumpAndSettle();
      expect(find.text('Review'), findsNothing);
      expect(find.text('Pending 1'), findsOneWidget);
    },
  );
}
