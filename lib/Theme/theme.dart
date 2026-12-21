import 'package:spring_autumn/Theme/app_type.dart';
import 'package:flutter/material.dart';

// The neutral palettes use primary as a surface. Dialog actions need the
// contrasting accent instead, including when a custom palette is disabled.
ThemeData _withActions(ThemeData theme) {
  final c = theme.colorScheme;
  final ink = monochromeOn(c.tertiary);
  return theme.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.tertiary,
        foregroundColor: ink,
        iconColor: ink,
        textStyle: AppType.tileTitle,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.tertiary,
        iconColor: c.tertiary,
        textStyle: AppType.tileTitle,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.tertiary,
        iconColor: c.tertiary,
        textStyle: AppType.tileTitle,
      ),
    ),
  );
}

final ThemeData lightmode = _withActions(
  ThemeData(
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    brightness: Brightness.light,
    fontFamily: 'Quicksand',
    textTheme: AppType.textTheme,
    listTileTheme: AppType.tiles(const ColorScheme.light()),

    colorScheme: ColorScheme.light(
      surface: const Color.fromRGBO(247, 247, 247, 1.0),
      primary: Colors.grey.shade300,
      onPrimary: Colors.black,
      primaryContainer: const Color(0xff07337e),
      onPrimaryContainer: Colors.white,
      surfaceContainer: Colors.grey.shade300,
      onTertiary: Colors.white,
      secondary: Colors.grey.shade700,
      tertiary: Colors.black,
    ),
  ),
);
final ThemeData darkmode = _withActions(
  ThemeData(
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    brightness: Brightness.dark,
    fontFamily: 'Quicksand',
    textTheme: AppType.textTheme,
    listTileTheme: AppType.tiles(const ColorScheme.dark()),
    colorScheme: ColorScheme.dark(
      surface: Colors.black,
      primary: Colors.grey.shade900,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xff07337e),
      onPrimaryContainer: Colors.white,
      surfaceContainer: Colors.grey.shade900,
      onTertiary: Colors.black,
      secondary: Colors.grey.shade600,
      tertiary: Colors.white,
    ),
  ),
);

/// Only tint surfaces. Text and controls keep a minimum contrast even at full tint.
typedef PaletteSettings = ({Color seed, bool enabled, double tint, bool black});

double contrast(Color a, Color b) {
  final ratio = (a.computeLuminance() + .05) / (b.computeLuminance() + .05);
  return ratio < 1 ? 1 / ratio : ratio;
}

Color _legible(Color color, Color background, Color toward) {
  if (contrast(color, background) >= 4.5) return color;
  var lo = 0.0, hi = 1.0;
  for (var i = 0; i < 9; i++) {
    final mid = (lo + hi) / 2;
    if (contrast(Color.lerp(color, toward, mid)!, background) >= 4.5) {
      hi = mid;
    } else {
      lo = mid;
    }
  }
  return Color.lerp(color, toward, hi)!;
}

Color monochromeOn(Color background) =>
    background.computeLuminance() > .179 ? Colors.black : Colors.white;

extension ComponentColors on ColorScheme {
  Color get drawerTitleBackground {
    final inverse = Color(tertiary.toARGB32() ^ 0x00ffffff);
    return _legible(inverse, tertiary, monochromeOn(tertiary));
  }

  Color get fieldOutline => Color.lerp(surface, tertiary, .32)!;
  Color get fieldHint => _legible(
    Color.lerp(surface, onSurface, .54)!,
    surface,
    monochromeOn(surface),
  );

  // Resolve once per palette, even when a long list rebuilds during a fling.
  static final _amounts = Expando<({Color gain, Color debt})>();
  ({Color gain, Color debt}) get _tileColors {
    return _amounts[this] ??= (
      gain: _legible(
        const Color(0xff00ff00),
        surfaceContainer,
        monochromeOn(surfaceContainer),
      ),
      debt: _legible(
        const Color(0xffff0000),
        surfaceContainer,
        monochromeOn(surfaceContainer),
      ),
    );
  }

  Color get tileGain => _tileColors.gain;
  Color get tileDebt => _tileColors.debt;
}

extension FinanceColors on ColorScheme {
  Color get income => brightness == Brightness.dark
      ? const Color(0xff69e5ae)
      : const Color(0xff00603c);
  Color get expense => brightness == Brightness.dark
      ? const Color(0xffff949f)
      : const Color(0xffa21432);
}

abstract final class InsanityTheme {
  static final _cache = <(bool, PaletteSettings), ThemeData>{};
  static ColorScheme colors(bool dark, PaletteSettings settings) {
    final base = (dark ? darkmode : lightmode).colorScheme;
    if (!settings.enabled) return base;
    final seed = settings.seed.withAlpha(255);
    final hsl = HSLColor.fromColor(seed);
    // Bound saturation on large surfaces so vivid seeds never dominate the text.
    final dye = hsl
        .withLightness(.50)
        .withSaturation(hsl.saturation.clamp(0.0, .78))
        .toColor();
    final tint = settings.tint.clamp(0.0, 1.0);
    Color layer(int grey, double strength) => Color.lerp(
      Color.fromARGB(255, grey, grey, grey),
      dye,
      strength * tint,
    )!;
    final canvas = dark && settings.black
        ? Colors.black
        : layer(dark ? 13 : 250, dark ? .095 : .065);
    final card = layer(dark ? 31 : 238, .16);
    final high = layer(dark ? 40 : 231, .20);
    final highest = layer(dark ? 46 : 225, .22);
    final ink = dark ? Colors.white : Colors.black;
    final text = layer(dark ? 247 : 23, .05);
    final accent = _legible(seed, highest, ink);
    final onAccent = accent.computeLuminance() > .179
        ? Colors.black
        : Colors.white;
    // Existing filled secondary controls use white labels in both modes.
    final button = _legible(dye, Colors.white, Colors.black);
    return base.copyWith(
      surface: canvas,
      onSurface: text,
      surfaceTint: Colors.transparent,
      surfaceDim: dark ? canvas : highest,
      surfaceBright: dark ? highest : canvas,
      surfaceContainerLowest: canvas,
      surfaceContainerLow: layer(dark ? 22 : 244, .115),
      surfaceContainer: card,
      surfaceContainerHigh: high,
      surfaceContainerHighest: highest,
      onSurfaceVariant: _legible(Color.lerp(text, canvas, .25)!, highest, ink),
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: button,
      onPrimaryContainer: Colors.white,
      secondary: button,
      onSecondary: Colors.white,
      secondaryContainer: highest,
      onSecondaryContainer: text,
      tertiary: accent,
      onTertiary: onAccent,
      tertiaryContainer: card,
      onTertiaryContainer: accent,
      outline: Color.lerp(text, canvas, .5),
      outlineVariant: Color.lerp(text, canvas, .82),
      inverseSurface: text,
      onInverseSurface: canvas,
      inversePrimary: _legible(seed, text, canvas),
    );
  }

  static ThemeData resolve(bool dark, PaletteSettings settings) {
    if (!settings.enabled) return dark ? darkmode : lightmode;
    final key = (dark, settings);
    final cached = _cache[key];
    if (cached != null) return cached;
    if (_cache.length >= 8) _cache.remove(_cache.keys.first);
    final c = colors(dark, settings);
    return _cache[key] = _withActions(
      ThemeData(
        highlightColor: Colors.transparent,
        splashColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        brightness: c.brightness,
        fontFamily: 'Quicksand',
        textTheme: AppType.textTheme,
        listTileTheme: AppType.tiles(c),
        colorScheme: c,
        scaffoldBackgroundColor: c.surface,
        canvasColor: c.surface,
        cardColor: c.surfaceContainer,
        dividerColor: c.outlineVariant,
        iconTheme: IconThemeData(color: c.tertiary),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: c.tertiary,
          foregroundColor: c.onTertiary,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: c.surface,
          foregroundColor: c.onSurface,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: c.surfaceContainerLow,
          modalBackgroundColor: c.surfaceContainerLow,
          surfaceTintColor: Colors.transparent,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: c.surfaceContainerHigh,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: CardThemeData(
          color: c.surfaceContainer,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: c.primary,
          selectionColor: c.primary.withValues(alpha: .25),
          selectionHandleColor: c.primary,
        ),
      ),
    );
  }
}
