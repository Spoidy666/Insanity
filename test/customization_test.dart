import 'package:spring_autumn/Widgets/Cards/home_balance_container.dart';
import 'package:spring_autumn/Widgets/Graphs/pie_chart.dart';
import 'package:spring_autumn/Widgets/Graphs/bar_graph.dart';
import 'package:spring_autumn/Theme/glass.dart';
import 'package:spring_autumn/Widgets/Transaction/add_transaction_sheet.dart';
import 'package:spring_autumn/Widgets/Custom/custom_toggle.dart';
import 'package:spring_autumn/Widgets/Custom/choice_sheet.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Widgets/Custom/custom_text_field.dart';
import 'package:spring_autumn/Widgets/Custom/settings_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Bloc/Settings/font_size.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Bloc/theme_state.dart';
import 'package:spring_autumn/Pages/main_page.dart';
import 'package:spring_autumn/Settings/customization_page.dart';
import 'package:spring_autumn/Theme/theme.dart';
import 'package:spring_autumn/Widgets/Cards/transaction_tile.dart';

void main() {
  late SharedPreferences prefs;
  late CustomizationCubit cubit;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_currency': 'usd'});
    prefs = await SharedPreferences.getInstance();
    cubit = CustomizationCubit(prefs);
  });
  tearDown(() => cubit.close());
  test(
    'Settings persist, validate and reset only the requested scope',
    () async {
      cubit.update(Option.spacing, 8);
      cubit.update(Option.spacing, 99);
      cubit.update(Option.private, true);
      cubit.update(Option.left, 'None');
      await cubit.persist();
      expect(Customization.load(prefs)[Option.spacing], 8);
      cubit.update(Option.style, 'Minimal');
      expect(cubit.state[Option.style], 'Minimal');
      expect(cubit.state[Option.private], true);
      expect(cubit.state[Option.left], 'None');
      cubit.reset(Section.tiles);
      expect(cubit.state[Option.style], 'Grouped');
      expect(cubit.state[Option.insights], false);
      cubit.reset();
      expect(cubit.state, const Customization());
      expect(prefs.getString('app_currency'), 'usd');
      await prefs.setString(CustomizationCubit.key, 'bad');
      expect(Customization.load(prefs), const Customization());
    },
  );
  Future<void> mount(WidgetTester tester, Widget page) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 680);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cubit),
          BlocProvider(create: (_) => CurrencyCubit()),
          BlocProvider(create: (_) => FontSizeCubit(prefs)),
          BlocProvider(create: (_) => ThemeBloc(preferences: prefs)),
        ],
        child: MaterialApp(theme: darkmode, home: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Theme picker switches between manual and system mode', (
    tester,
  ) async {
    await mount(tester, CustomizationPage(navigate: (_) {}));
    expect(find.text('System'), findsOneWidget);
    for (final name in ['Dark', 'Light', 'System']) {
      await tester.tap(find.text('Theme mode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
      expect(find.text(name), findsOneWidget);
      expect(
        prefs.getBool('isDarkMode'),
        name == 'System' ? null : name == 'Dark',
      );
    }
  });

  testWidgets('Chart preview changes type and resets without ledger access', (
    tester,
  ) async {
    await mount(tester, const SectionPage(section: Section.charts));
    expect(find.byType(CategoryDonut), findsOneWidget);
    await tester.tap(find.text('Default chart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bars'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryBars), findsOneWidget);
    cubit.reset(Section.charts);
    await tester.pumpAndSettle();
    expect(find.byType(CategoryDonut), findsOneWidget);
  });
  testWidgets('Layout link opens tile customization', (tester) async {
    OverlayPage? page;
    await mount(tester, CustomizationPage(navigate: (p) => page = p));
    await tester.drag(find.text('Font size'), const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Transaction tiles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transaction tiles'));
    expect(page, OverlayPage.tiles);
  });
  testWidgets(
    'Preview reflects changes at large text sizes without ledger access',
    (tester) async {
      await mount(tester, const SectionPage(section: Section.tiles));
      expect(find.byType(TransactionTile), findsNWidgets(2));
      await tester.tap(find.text('Tile size'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compact'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TransactionTile>(find.byType(TransactionTile).first)
            .options
            .tileHeight,
        60,
      );
      final firstTile = find.descendant(
        of: find.byType(TransactionTile).first,
        matching: find.byType(ListTile),
      );
      final center = tester.getCenter(firstTile).dy;
      final title = tester.getRect(find.text('Coffee'));
      final subtitle = tester.getRect(find.text('Food · UPI'));
      expect((title.top + subtitle.bottom) / 2, closeTo(center, 1));
      final leading = tester.widget<ListTile>(firstTile).leading!;
      expect(tester.getCenter(find.byWidget(leading)).dy, closeTo(center, 1));
      cubit.update(Option.icons, false);
      cubit.update(Option.subtitle, 'None');
      cubit.update(Option.size, 'Comfortable');
      cubit.update(Option.spacing, 12);
      await tester.pumpAndSettle();
      expect(find.text('Food · UPI'), findsNothing);
      final tile = tester.widget<ListTile>(
        find
            .descendant(
              of: find.byType(TransactionTile),
              matching: find.byType(ListTile),
            )
            .first,
      );
      expect(tile.leading, isNull);
      expect(tile.subtitle, isNull);
    },
  );
  testWidgets('Preview modes respond to settings without a live account', (
    tester,
  ) async {
    for (final section in [Section.home, Section.groups, Section.gestures]) {
      if (section == Section.groups) {
        cubit.update(Option.grouping, 'Day');
        cubit.update(Option.collapse, true);
      }
      await mount(
        tester,
        SectionPage(key: ValueKey(section), section: section),
      );
      expect(find.text('Live preview'), findsOneWidget);
      if (section == Section.home) {
        cubit.update(Option.insights, true);
        cubit.update(Option.private, true);
        await tester.pumpAndSettle();
        expect(find.byType(HomeBalanceContainer), findsOneWidget);
        expect(find.text('••••'), findsNWidgets(6));
        await tester.tap(find.byTooltip('Show balance'));
        await tester.pumpAndSettle();
        expect(find.text('••••'), findsNothing);
        expect(find.text('Largest expense'), findsOneWidget);
      } else if (section == Section.groups) {
        await tester.tap(find.text('Today'));
        await tester.pumpAndSettle();
        expect(find.byType(TransactionTile), findsNothing);
      } else {
        await tester.dragFrom(
          tester.getCenter(find.text('Coffee')),
          const Offset(-160, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('Swipe left · Delete'), findsOneWidget);
      }
    }
  });
  testWidgets('Settings rows share a height and allow long values to wrap', (
    tester,
  ) async {
    const email = 'long.address.for.testing@verylongdomain.example';
    await mount(
      tester,
      Scaffold(
        body: SettingsPanel(
          children: [
            SettingsRow(
              icon: Icons.settings_outlined,
              title: 'Layout',
              onTap: () {},
            ),
            SettingsRow(
              icon: Icons.payments_outlined,
              title: 'Currency',
              value: 'INR',
              onTap: () {},
            ),
            const SettingsRow(
              icon: Icons.mail_outline,
              title: 'Email',
              value: email,
            ),
          ],
        ),
      ),
    );
    final tiles = find.byType(ListTile);
    expect(tester.getSize(tiles.at(0)).height, 56);
    expect(tester.getSize(tiles.at(1)).height, 56);
    expect(tester.getSize(tiles.at(2)).height, greaterThan(56));
    expect(
      tester.getTopLeft(find.text('Layout')).dx,
      tester.getTopLeft(find.text('Currency')).dx,
    );
    expect(
      tester.getRect(tiles.last).contains(tester.getCenter(find.text(email))),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Panel, field and button share the radius and light labels stay dark',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            theme: lightmode,
            home: Scaffold(
              body: Column(
                children: [
                  const SettingsPanel(
                    children: [
                      ListTile(title: Text('Currency')),
                      ListTile(title: Text('Email')),
                    ],
                  ),
                  CustomTextField(
                    controller: controller,
                    label: 'Name',
                    keyType: TextInputType.text,
                  ),
                  CustomButtonOne(text: 'Save', onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      final text = tester.widget<RichText>(
        find.descendant(
          of: find.text('Currency'),
          matching: find.byType(RichText),
        ),
      );
      expect(
        contrast(
          text.text.style!.color!,
          lightmode.colorScheme.surfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(tester.getSize(find.byType(ListTile).first).height, 56);
      expect(find.byType(Divider), findsOneWidget);
      for (final n in [13, 24, 0]) {
        if (n != 13) cubit.update(Option.corners, n);
        await tester.pumpAndSettle();
        final expected = BorderRadius.circular(n.toDouble());
        final input = tester.widget<TextField>(find.byType(TextField));
        expect(
          (input.decoration!.border! as OutlineInputBorder).borderRadius,
          expected,
        );
        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        expect(
          (button.style!.shape!.resolve({}) as RoundedRectangleBorder)
              .borderRadius,
          expected,
        );
        expect(
          tester
              .widget<Material>(
                find
                    .descendant(
                      of: find.byType(SettingsPanel),
                      matching: find.byType(Material),
                    )
                    .first,
              )
              .borderRadius,
          expected,
        );
      }
    },
  );
  testWidgets(
    'Selection sheet uses light foreground and commits only on Save',
    (tester) async {
      String? saved;
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            theme: lightmode,
            home: Scaffold(
              body: Builder(
                builder: (context) => CustomButtonOne(
                  text: 'Change',
                  onTap: () async {
                    saved = await chooseOption<String>(
                      context,
                      title: 'Payment method',
                      choices: const {'cash': 'Cash', 'card': 'Card'},
                      selected: 'cash',
                      confirm: 'Save',
                      icon: choiceIcon,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      final label = tester.widget<RichText>(
        find.descendant(of: find.text('Card'), matching: find.byType(RichText)),
      );
      expect(
        contrast(
          label.text.style!.color!,
          lightmode.colorScheme.surfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
      await tester.tap(find.text('Card'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, 'card');
    },
  );
  testWidgets(
    'Automatic uses the initial even for an icon name and allows switching back',
    (tester) async {
      await mount(tester, const Scaffold(body: AddCategorySheet()));
      await tester.enterText(find.byType(TextField), 'Coffee');
      await tester.pumpAndSettle();
      expect(find.text('C'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      await tester.tap(find.byTooltip('Gift'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
      await tester.tap(find.text('Automatic'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    },
  );
  testWidgets('Custom switch responds to row and thumb, speed has no replay', (
    tester,
  ) async {
    await mount(tester, CustomizationPage(navigate: (_) {}));
    expect(find.text('Replay'), findsNothing);
    await mount(tester, const SectionPage(section: Section.home));
    expect(find.byType(CustomToggle), findsWidgets);
    await tester.ensureVisible(find.text('Quick insights'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick insights'));
    await tester.pumpAndSettle();
    expect(cubit.state[Option.insights], true);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(CustomToggle, 'Quick insights'),
        matching: find.byIcon(Icons.check_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(cubit.state[Option.insights], false);
  });

  test('First launch defaults and explicit overrides', () async {
    final original = glassConfig.value;
    addTearDown(() => glassConfig.value = original);
    await loadGlassConfig();
    final glass = glassConfig.value;
    expect(glass.snackbar, isTrue);
    expect(glass.navbar || glass.fab || glass.button || glass.drawer, isFalse);
    await prefs.setBool('glass_snackbar', false);
    await loadGlassConfig();
    expect(glassConfig.value.snackbar, isFalse);
    const defaults = <Option, Object>{
      Option.balance: 'Modern',
      Option.monthly: true,
      Option.insights: false,
      Option.breakdown: 'Expandable',
      Option.filters: true,
      Option.search: true,
      Option.style: 'Grouped',
      Option.size: 'Normal',
      Option.icons: true,
      Option.shape: 'Circle',
      Option.subtitle: 'Category + method',
      Option.signs: false,
      Option.grouping: 'Month',
      Option.monthlyNet: true,
      Option.collapse: true,
      Option.left: 'Delete',
      Option.right: 'Edit',
      Option.hold: 'Select',
      Option.haptics: true,
    };
    for (final entry in defaults.entries) {
      expect(cubit.state[entry.key], entry.value, reason: entry.key.name);
    }
    cubit.update(Option.signs, true);
    cubit.update(Option.collapse, false);
    cubit.update(Option.defaultChart, 'Line');
    cubit.update(Option.grouping, 'Day');
    await cubit.persist();
    expect(Customization.load(prefs)[Option.signs], true);
    expect(Customization.load(prefs)[Option.collapse], false);
    expect(Customization.load(prefs)[Option.defaultChart], 'Line');
    expect(Customization.load(prefs)[Option.grouping], 'Day');
  });

  testWidgets(
    'System uses live brightness until a manual override, then follows again',
    (tester) async {
      final dispatcher = tester.platformDispatcher;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      final bloc = ThemeBloc(preferences: prefs);
      addTearDown(bloc.close);
      expect(bloc.state.mode, ThemeMode.system);
      expect(bloc.state.isDark, true);
      expect(bloc.state.useAccent, false);
      dispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(bloc.state.isDark, false);
      bloc.add(const SetThemeMode(ThemeMode.light));
      await tester.pumpAndSettle();
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(bloc.state.isDark, false);
      expect(ThemeState.read(prefs).mode, ThemeMode.light);
      bloc.add(const SetThemeMode(ThemeMode.system));
      await tester.pumpAndSettle();
      expect(bloc.state.isDark, true);
      expect(ThemeState.read(prefs).mode, ThemeMode.system);
      expect(prefs.containsKey('isDarkMode'), false);
    },
  );
}
