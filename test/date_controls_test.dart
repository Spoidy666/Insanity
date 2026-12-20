import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_autumn/Bloc/Settings/font_size.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Theme/theme.dart';
import 'package:spring_autumn/Widgets/Custom/custom_app_bar.dart';
import 'package:spring_autumn/Widgets/Custom/custom_date_picker.dart';
import 'package:spring_autumn/Widgets/Custom/font_size_slider.dart';
import 'package:spring_autumn/Widgets/Transaction/transaction_controls.dart';

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('Filter supports month, day, cancel and clear on small screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 560);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    DateFilter? result = DateFilter(DateTime(2021, 5, 12), DateFilterMode.day);
    await tester.pumpWidget(
      MaterialApp(
        theme: darkmode,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DateFilterButton(
              filter: result,
              onChanged: (v) => setState(() => result = v),
            ),
          ),
        ),
      ),
    );
    await tap(tester, find.byType(DateFilterButton));
    await tap(tester, find.text('Month'));
    await tap(tester, find.text('Feb'));
    await tap(tester, find.text('Apply'));
    expect(result?.mode, DateFilterMode.month);
    expect(result?.date, DateTime(2021, 2));
    await tap(tester, find.byType(DateFilterButton));
    await tap(tester, find.text('Day'));
    await tap(tester, find.text('14'));
    await tap(tester, find.text('Apply'));
    expect(result?.date, DateTime(2021, 2, 14));
    await tap(tester, find.byType(DateFilterButton));
    await tap(tester, find.byTooltip('Close'));
    expect(result?.date, DateTime(2021, 2, 14));
    await tap(tester, find.byType(DateFilterButton));
    await tap(tester, find.text('All time'));
    expect(result, isNull);
  });
  testWidgets(
    'Transaction date accepts manual entry and rejects out-of-range dates',
    (tester) async {
      DateTime? picked;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightmode,
          home: Scaffold(
            body: TransactionDateField(
              selectedDate: DateTime(2021, 5),
              onChanged: (d) => picked = d,
            ),
          ),
        ),
      );
      await tap(tester, find.byType(TransactionDateField));
      expect(find.text('Month'), findsNothing);
      await tap(tester, find.byTooltip('Enter date'));
      await tester.enterText(find.byType(TextField), '01/02/1999');
      await tap(tester, find.text('Select'));
      expect(picked, isNull);
      await tester.enterText(find.byType(TextField), '01/02/2020');
      await tap(tester, find.text('Select'));
      expect(picked, DateTime(2020, 1, 2));
    },
  );
  testWidgets('Slider updates and percentage resets', (tester) async {
    final font = FontSizeCubit();
    addTearDown(font.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(value: font, child: const FontSizeSlider()),
        ),
      ),
    );
    await tester.drag(find.byType(Slider), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(font.state, 120);
    await tap(tester, find.text('120%'));
    expect(font.state, 100);
  });
  for (final dark in [true, false]) {
    testWidgets('Scrolled toolbar stays flat with neutral icons, dark $dark', (
      tester,
    ) async {
      final theme = InsanityTheme.resolve(dark, (
        seed: const Color(0xffaa3366),
        enabled: true,
        tint: .7,
        black: false,
      ));
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            appBar: CustomAppBar(title: '', onMenuTap: () {}),
            body: ListView(children: const [SizedBox(height: 2000)]),
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      final surface = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(AppBar),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(surface.color, theme.scaffoldBackgroundColor);
      expect(surface.elevation, 0);
      final icons = tester.widgetList<Icon>(
        find.descendant(of: find.byType(AppBar), matching: find.byType(Icon)),
      );
      expect(icons.length, 2);
      for (final icon in icons) {
        expect(icon.color, dark ? Colors.white : Colors.black);
      }
    });
  }
}
