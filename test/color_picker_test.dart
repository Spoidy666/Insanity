import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'dart:io';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/theme_state.dart';
import 'package:spring_autumn/Widgets/color_picker_wheel.dart';
import 'package:spring_autumn/Theme/theme.dart';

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
  late ThemeBloc bloc;

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> mount(WidgetTester tester, {bool dark = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'isDarkMode': dark});
    bloc = ThemeBloc();
    addTearDown(bloc.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? darkmode : lightmode,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showColorPicker(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await open(tester);
  }

  testWidgets('Preview, dismiss, apply, recall and reset a preset', (
    tester,
  ) async {
    await mount(tester, dark: true);
    await tester.tap(find.byTooltip('Iris'));
    await tester.pumpAndSettle();
    expect(bloc.state.useAccent, false);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(bloc.state.useAccent, false);
    await open(tester);
    await tester.tap(find.byTooltip('Iris'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(bloc.state.accentColor, const Color(0xff7864ee));
    expect(bloc.state.isDark, true);
    await open(tester);
    expect(find.text('Recently used'), findsOneWidget);
    await tester.tap(find.text('Use default'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(bloc.state.useAccent, false);
  });
  testWidgets('Tint, AMOLED and mode linking change only after Apply', (
    tester,
  ) async {
    await mount(tester, dark: true);
    await tester.tap(find.byTooltip('Iris'));
    await tester.pumpAndSettle();
    final slider = find.byType(Slider);
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    await tester.drag(slider, const Offset(-150, 0));
    await tester.pumpAndSettle();
    for (final label in ['AMOLED black', 'Link light and dark colors']) {
      final toggle = find.text(label);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
    }
    expect(bloc.state.useAccent, false);
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(bloc.state.dark.tint, lessThan(.68));
    expect(bloc.state.dark.black, true);
    expect(bloc.state.light.enabled, false);
    expect(bloc.state.linked, false);
  });
  testWidgets('Custom wheel and hex entry work on a small screen', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(find.text('#2196F3'), findsOneWidget);
    await tester.tapAt(
      tester.getCenter(find.byType(ColorPickerArea)) + const Offset(65, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('#2196F3'), findsNothing);
    expect(bloc.state.useAccent, false);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '#2255CC');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(320, 540);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(bloc.state.accentColor, const Color(0xff2255cc));
    expect(bloc.state.useAccent, true);
  });
  testWidgets(
    'Applying the default when already disabled leaves the accent off',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await mount(tester);
      expect(
        tester.getSize(find.widgetWithText(CustomButtonOne, 'Apply')).height,
        greaterThanOrEqualTo(48),
      );
      final reset = tester.widget<CustomButtonOne>(
        find.widgetWithText(CustomButtonOne, 'Use default'),
      );
      expect(reset.onTap, isNull);
      expect(find.widgetWithText(CustomButtonOne, 'Apply'), findsOneWidget);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(bloc.state.useAccent, false);
    },
  );
}
