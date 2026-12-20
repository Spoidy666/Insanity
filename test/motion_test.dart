import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'package:spring_autumn/Widgets/Custom/custom_scroll_physics.dart';
import 'package:spring_autumn/Widgets/Custom/custom_bottom_navbar.dart';

void main() {
  testWidgets('Nested overlays slide the full width on push and pop', (
    tester,
  ) async {
    Widget app(int depth) => MaterialApp(
      home: MotionPages(
        index: 0,
        settingsPage: 'settings',
        tabs: const [SizedBox.expand()],
        overlays: {
          'settings': const SizedBox.expand(),
          if (depth > 1)
            'customization': const SizedBox.expand(
              key: ValueKey('customization'),
            ),
          if (depth > 2) 'glass': const SizedBox.expand(key: ValueKey('glass')),
        },
      ),
    );
    await tester.pumpWidget(app(1));
    final width = tester.getSize(find.byType(MotionPages)).width;
    for (final (level, key) in [(2, 'customization'), (3, 'glass')]) {
      await tester.pumpWidget(app(level));
      expect(tester.getTopLeft(find.byKey(ValueKey(key))).dx, width);
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        tester.getTopLeft(find.byKey(ValueKey(key))).dx,
        closeTo(width * (1 - Curves.easeInOutCubic.transform(.5)), 1),
      );
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(app(2));
    await tester.pump(const Duration(milliseconds: 150));
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('glass'))).dx,
      closeTo(width * Curves.easeInOutCubic.transform(.5), 1),
    );
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Tapping rapidly preserves slide positions and settles on the last tab',
    (tester) async {
      var index = 0;
      const labels = ['Home', 'Wallet', 'Expenses', 'Savings', 'Recurring'];
      final key = GlobalKey<MotionPagesState>();
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              bottomNavigationBar: CustomBottomNavBar(
                currentIndex: index,
                onTap: (i) {
                  if (i == index) {
                    key.currentState!.scrollToTop();
                    return;
                  }
                  setState(() => index = i);
                },
              ),
              body: MotionPages(
                key: key,
                index: index,
                overlays: const {},
                tabs: [
                  for (var i = 0; i < 5; i++)
                    ColoredBox(
                      key: ValueKey('view$i'),
                      color: Colors.white,
                      child: ListView(
                        primary: true,
                        children: [
                          SizedBox(height: 2000, child: Text('row$i')),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      Finder page(int i) => find.byKey(ValueKey('view$i'));
      double x(int i) => tester.getTopLeft(page(i)).dx;
      final width = tester.getSize(page(0)).width;
      Future<void> select(int i) async {
        await tester.tap(find.text(labels[i]));
        await tester.pump();
      }

      await select(1);
      await tester.pumpAndSettle();
      await select(2);
      await tester.pump(const Duration(milliseconds: 80));
      final expensesX = x(2);
      expect(expensesX, inExclusiveRange(0, width));
      await select(1);
      expect(x(1), -width);
      expect(x(2), closeTo(expensesX, .01));
      await tester.pump(const Duration(milliseconds: 90));
      expect(x(1), inExclusiveRange(-width, 0));
      expect(x(2), lessThan(expensesX));
      await tester.pumpAndSettle();
      expect(x(1), 0);
      expect(page(2), findsNothing);
      expect(find.byType(RawImage), findsNothing);
      await select(4);
      expect(x(4), width);
      await tester.pump(const Duration(milliseconds: 70));
      final before = x(4);
      expect(before, inExclusiveRange(0, width));
      await select(1);
      expect(x(4), closeTo(before, .01));
      expect(x(1), -width);
      await tester.pump(const Duration(milliseconds: 60));
      final left = x(1);
      expect(left, inExclusiveRange(-width, 0));
      await select(4);
      expect(x(1), closeTo(left, .01));
      for (final i in [3, 0, 2, 1, 4, 0, 4, 3, 2, 2, 4, 1, 0, 3, 1, 2]) {
        await select(i);
        await tester.pump(const Duration(milliseconds: 28));
        expect(index, i);
        expect(tester.takeException(), isNull);
      }
      await tester.pump(const Duration(milliseconds: 401));
      await tester.pump();
      expect(x(2), 0);
      for (final i in [0, 1, 3, 4]) {
        expect(page(i), findsNothing);
      }
      await tester.drag(page(2), const Offset(0, -320));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('row2')).dy, lessThan(0));
      await select(2);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('row2')).dy, 0);
    },
  );

  testWidgets(
    'Direct jumps skip intermediate pages and keep scroll positions',
    (tester) async {
      final visited = <int>{};
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Widget app(int index, {bool reduced = false, bool overlay = false}) =>
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Scaffold(
                body: MotionPages(
                  index: index,
                  settingsPage: 'details',
                  overlays: {if (overlay) 'details': const Text('Details')},
                  tabs: [
                    for (var i = 0; i < 5; i++)
                      Builder(
                        builder: (_) {
                          visited.add(i);
                          return i == 0
                              ? ListView(
                                  controller: controller,
                                  children: const [SizedBox(height: 2000)],
                                )
                              : Text('page $i');
                        },
                      ),
                  ],
                ),
                bottomNavigationBar: CustomBottomNavBar(
                  currentIndex: index,
                  onTap: (_) {},
                ),
              ),
            ),
          );
      await tester.pumpWidget(app(0));
      controller.jumpTo(350);
      await tester.pumpWidget(app(4));
      await tester.pump(const Duration(milliseconds: 70));
      expect(visited, {0, 4});
      await tester.pumpWidget(app(2));
      await tester.pumpAndSettle();
      expect(find.text('page 2'), findsOneWidget);
      expect(find.text('page 4'), findsNothing);
      await tester.pumpWidget(app(2, overlay: true));
      final width = tester.getSize(find.byType(MotionPages)).width;
      expect(tester.getTopLeft(find.text('Details')).dx, width);
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        tester.getTopLeft(find.text('Details')).dx,
        closeTo(width * (1 - Curves.easeInOutCubic.transform(.5)), 1),
      );
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      await tester.pumpWidget(app(2));
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        tester.getTopLeft(find.text('Details')).dx,
        closeTo(width * Curves.easeInOutCubic.transform(.5), 1),
      );
      await tester.pumpAndSettle();
      expect(find.text('Details', skipOffstage: false), findsNothing);
      await tester.pumpWidget(app(0, reduced: true));
      expect(find.text('page 2'), findsNothing);
      expect(controller.offset, 350);
      expect(visited, {0, 2, 4});
    },
  );
  testWidgets(
    'Fling deferral uses viewport height independent of display density',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      final context = tester.element(find.byType(SizedBox).first);
      const physics = BouncingScrollPhysicsModified();
      for (final density in [1.0, 3.0]) {
        final metrics = FixedScrollMetrics(
          minScrollExtent: 0,
          maxScrollExtent: 3000,
          pixels: 200,
          viewportDimension: 600,
          axisDirection: AxisDirection.down,
          devicePixelRatio: density,
        );
        expect(
          physics.recommendDeferredLoading(1200, metrics, context),
          isFalse,
        );
        expect(
          physics.recommendDeferredLoading(-1600, metrics, context),
          isTrue,
        );
        expect(physics.applyPhysicsToUserOffset(metrics, 20), 20);
      }
    },
  );
}
