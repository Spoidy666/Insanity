import 'package:flutter/material.dart';

abstract final class AppType {
  static const caption = 13.0,
      body = 14.0,
      label = 15.0,
      section = 17.0,
      title = 20.0;
  static const balance = 42.0;
  static const tileTitle = TextStyle(
    fontFamily: 'Quicksand',
    fontSize: label,
    fontWeight: FontWeight.w600,
  );
  static const tileSubtitle = TextStyle(
    fontFamily: 'Quicksand',
    fontSize: caption,
    fontWeight: FontWeight.w500,
  );
  static const heading = TextStyle(
    fontFamily: 'Quicksand',
    fontSize: section,
    fontWeight: FontWeight.w700,
  );
  static const pageTitle = TextStyle(
    fontFamily: 'Quicksand',
    fontSize: title,
    fontWeight: FontWeight.w600,
  );
  static const textTheme = TextTheme(
    titleLarge: pageTitle,
    titleMedium: tileTitle,
    titleSmall: TextStyle(fontSize: body, fontWeight: FontWeight.w600),
    headlineSmall: pageTitle,
    headlineMedium: pageTitle,
    bodyLarge: TextStyle(fontSize: label),
    bodyMedium: TextStyle(fontSize: body),
    bodySmall: TextStyle(fontSize: caption),
    labelLarge: tileTitle,
    labelMedium: tileSubtitle,
  );
  static ListTileThemeData tiles(ColorScheme c) => ListTileThemeData(
    horizontalTitleGap: 16,
    minTileHeight: 56,
    titleTextStyle: tileTitle.copyWith(color: c.onSurface),
    subtitleTextStyle: tileSubtitle.copyWith(color: c.onSurfaceVariant),
  );
  static const buttonHeight = 48.0;
}
