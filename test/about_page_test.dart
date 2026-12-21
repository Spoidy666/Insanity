import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:spring_autumn/Pages/about_page.dart';
import 'package:spring_autumn/Theme/theme.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('About page supports large text and navigation (dark=$dark)', (
      t,
    ) async {
      PackageInfo.setMockInitialValues(
        appName: 'Insanity',
        packageName: 'example',
        version: '2.3.4',
        buildNumber: '17',
        buildSignature: '',
      );
      t.view.physicalSize = const Size(320, 620);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      var opened = false;
      await t.pumpWidget(
        MaterialApp(
          theme: InsanityTheme.resolve(dark, (
            seed: Colors.teal,
            enabled: dark,
            tint: .55,
            black: false,
          )),
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
              child: AboutPage(
                openSms: () {},
                openSecurity: () => opened = true,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('2.3.4  ·  Build 17'), findsOneWidget);
      expect(find.text('Spoidy'), findsOneWidget);
      expect(find.text('Buy Me a Coffee'), findsOneWidget);
      for (final title in ['Exchange rates', 'Open-source licences']) {
        final row = find.text(title);
        await t.ensureVisible(row);
        await t.pumpAndSettle();
        await t.tap(row);
        await t.pumpAndSettle();
      }
      expect(opened, isTrue);
      expect(find.byType(LicensePage), findsOneWidget);
    });
  }
}
