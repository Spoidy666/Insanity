import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/theme_state.dart';
import 'package:spring_autumn/Theme/glass.dart';
import 'package:spring_autumn/Widgets/Custom/custom_drawer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final bytes = File(
      'fonts/Quicksand-VariableFont_wght.ttf',
    ).readAsBytesSync();
    await (FontLoader(
      'Quicksand',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  late GlobalKey<DrawerScaffoldState> drawer;
  final page = find.byKey(const Key('page'));
  late List<int> visits;
  Future<void> mount(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    drawer = GlobalKey<DrawerScaffoldState>();
    visits = [];
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => ThemeBloc(),
        child: MaterialApp(
          theme: ThemeData(fontFamily: 'Quicksand'),
          home: DrawerScaffold(
            key: drawer,
            currentIndex: 0,
            onNavigate: visits.add,
            onOverlayNavigate: (_) {},
            child: const ColoredBox(
              key: Key('page'),
              color: Colors.blue,
              child: SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('A continuous drag keeps the drawer widget tree stable', (
    tester,
  ) async {
    await mount(tester);
    final drag = await tester.startGesture(const Offset(10, 230));
    await drag.moveBy(const Offset(30, 0));
    await tester.pump();
    final previous = debugOnRebuildDirtyWidget;
    var rebuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.findAncestorWidgetOfExactType<DrawerScaffold>() != null) {
        rebuilds++;
      }
    };
    try {
      for (var frame = 1; frame <= 60; frame++) {
        await drag.moveBy(const Offset(2, 0));
        await tester.pump(const Duration(microseconds: 8333));
        expect(tester.getTopLeft(page).dx, closeTo(30 + frame * 2, .01));
      }
    } finally {
      debugOnRebuildDirtyWidget = previous;
      await drag.up();
      await tester.pumpAndSettle();
    }
    expect(rebuilds, 0, reason: 'Drag frames should only update paint.');
  });

  testWidgets('Touch catches a moving drawer and reverses without jumping', (
    tester,
  ) async {
    await mount(tester);
    drawer.currentState!.toggleDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final x = tester.getTopLeft(page).dx;
    final drag = await tester.startGesture(const Offset(300, 200));
    await tester.pump(const Duration(milliseconds: 70));
    expect(tester.getTopLeft(page).dx, closeTo(x, .01));
    await drag.moveBy(const Offset(-45, 0));
    await tester.pump();
    expect(tester.getTopLeft(page).dx, closeTo(x - 45, .01));
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(page).dx, 0);
  });

  testWidgets('Glass menu shares its blur and keeps its tap targets', (
    tester,
  ) async {
    final original = glassConfig.value;
    addTearDown(() => glassConfig.value = original);
    glassConfig.value = original.copyWith(drawer: true);
    await mount(tester);
    drawer.currentState!.toggleDrawer();
    await tester.pumpAndSettle();
    expect(find.byType(BackdropGroup), findsOneWidget);
    await tester.tap(find.text('Expenses'));
    await tester.pumpAndSettle();
    expect(visits, [2]);
    expect(tester.getTopLeft(page).dx, 0);
  });

  testWidgets('A vertical gesture does not open the drawer', (tester) async {
    await mount(tester);
    await tester.dragFrom(const Offset(30, 290), const Offset(10, -160));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(page).dx, 0);
  });

  testWidgets(
    'Drag follows the finger, reverses and settles after cancellation',
    (tester) async {
      await mount(tester);
      final drag = await tester.startGesture(const Offset(10, 230));
      for (final x in [45.0, 120.0, 55.0]) {
        await drag.moveTo(Offset(10 + x, 230));
        await tester.pump();
        expect(tester.getTopLeft(page).dx, closeTo(x, .01));
      }
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(page).dx, 0);
    },
  );

  testWidgets(
    'Slow releases use the 40% threshold and tapping outside closes',
    (tester) async {
      await mount(tester);
      for (final distance in [65.0, 80.0]) {
        await tester.dragFrom(const Offset(10, 230), Offset(distance, 0));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(page).dx, distance < 72 ? 0 : 180);
      }
      await tester.tapAt(const Offset(300, 230));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(page).dx, 0);
      expect(visits, isEmpty);
    },
  );

  testWidgets('Short flings override position in both directions', (
    tester,
  ) async {
    await mount(tester);
    for (final sign in [1.0, -1.0]) {
      await tester.flingFrom(
        const Offset(240, 230),
        Offset(60 * sign, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(page).dx, sign > 0 ? 180 : 0);
    }
  });

  testWidgets('Can reverse an opening animation and still navigate once', (
    tester,
  ) async {
    await mount(tester);
    drawer.currentState!.toggleDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getTopLeft(page).dx, inExclusiveRange(0, 180));
    drawer.currentState!.toggleDrawer();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(page).dx, 0);
    drawer.currentState!.toggleDrawer();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(visits, [1]);
    expect(tester.getTopLeft(page).dx, 0);
  });
}
