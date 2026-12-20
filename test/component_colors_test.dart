import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_autumn/Theme/glass.dart';
import 'package:spring_autumn/Theme/theme.dart';
import 'package:spring_autumn/Widgets/Custom/custom_app_bar.dart';
import 'package:spring_autumn/Widgets/Custom/custom_text_field.dart';
import 'package:spring_autumn/Widgets/drawer_button.dart';

void main() {
  test('Pie labels pick the higher contrast black or white for every hue', () {
    for (var i = 0; i < 360; i++) {
      final slice = HSVColor.fromAHSV(1, i.toDouble(), .65, .85).toColor();
      final ink = monochromeOn(slice);
      expect(ink, anyOf(Colors.black, Colors.white));
      expect(contrast(ink, slice), greaterThanOrEqualTo(4.5));
    }
  });
  for (final dark in [true, false]) {
    final theme = InsanityTheme.resolve(dark, (
      seed: const Color(0xff8557fa),
      enabled: true,
      tint: .75,
      black: false,
    ));
    final c = theme.colorScheme;
    testWidgets('Drawer selection and neutral icons, dark mode $dark', (
      tester,
    ) async {
      final original = glassConfig.value;
      addTearDown(() => glassConfig.value = original);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                CustomDrawerButton(name: 'Home', i: Icons.home, onTap: () {}),
                CustomDrawerButton(
                  name: 'Graphs',
                  i: Icons.bar_chart,
                  onTap: () {},
                  isActive: true,
                ),
              ],
            ),
          ),
        ),
      );
      for (final glass in [false, true]) {
        glassConfig.value = original.copyWith(drawer: glass);
        await tester.pumpAndSettle();
        final neutral = dark ? Colors.white : Colors.black;
        expect(tester.widget<Text>(find.text('Home')).style!.color, neutral);
        expect(tester.widget<Icon>(find.byIcon(Icons.home)).color, neutral);
        expect(
          tester.widget<Text>(find.text('Graphs')).style!.color,
          monochromeOn(c.tertiary),
        );
        if (glass) {
          expect(
            tester
                .widgetList<Container>(find.byType(Container))
                .any(
                  (w) =>
                      w.decoration is BoxDecoration &&
                      (w.decoration as BoxDecoration).color == c.tertiary,
                ),
            isTrue,
          );
        } else {
          expect(
            tester
                .widget<ElevatedButton>(find.byType(ElevatedButton).last)
                .style!
                .backgroundColor!
                .resolve({}),
            c.tertiary,
          );
        }
      }
    });
    testWidgets(
      'Fields reserve accent for focus and keep hints muted, dark mode $dark',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: CustomTextField(
                controller: controller,
                label: 'Title',
                keyType: TextInputType.text,
              ),
            ),
          ),
        );
        final d = tester.widget<TextField>(find.byType(TextField)).decoration!;
        expect(d.enabledBorder!.borderSide.color, c.fieldOutline);
        expect(d.enabledBorder!.borderSide.color, isNot(c.tertiary));
        expect(d.focusedBorder!.borderSide.color, c.tertiary);
        expect(d.hintStyle!.color, c.fieldHint);
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isTrue,
        );
      },
    );
  }
  testWidgets('Settings app bar stays flat without a custom accent', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lightmode,
        home: Scaffold(
          appBar: CustomAppBar(title: 'Settings', onMenuTap: () {}),
          body: ListView(children: const [SizedBox(height: 2000)]),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();
    final bar = tester.widget<AppBar>(find.byType(AppBar));
    expect(bar.scrolledUnderElevation, 0);
    expect(bar.surfaceTintColor, Colors.transparent);
    final surface = tester.widget<Material>(
      find
          .descendant(of: find.byType(AppBar), matching: find.byType(Material))
          .first,
    );
    expect(surface.color, lightmode.scaffoldBackgroundColor);
    expect(surface.elevation, 0);
    expect(surface.shadowColor, Colors.transparent);
  });
}
