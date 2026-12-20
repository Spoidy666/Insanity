import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Theme/theme.dart';

/// =========================
/// EVENTS
/// =========================

abstract class ThemeEvent extends Equatable {
  const ThemeEvent();

  @override
  List<Object?> get props => [];
}

class LoadTheme extends ThemeEvent {}

class ToggleTheme extends ThemeEvent {}

class SetThemeMode extends ThemeEvent {
  const SetThemeMode(this.mode);
  final ThemeMode mode;
  @override
  List<Object?> get props => [mode];
}

class _SystemBrightnessChanged extends ThemeEvent {}

class ToggleAccent extends ThemeEvent {}

class ChangeAccentColor extends ThemeEvent {
  final Color color;
  const ChangeAccentColor(this.color);

  @override
  List<Object?> get props => [color];
}

class ApplyPalette extends ThemeEvent {
  final PaletteSettings settings;
  final bool linked;
  const ApplyPalette(this.settings, this.linked);
  @override
  List<Object?> get props => [settings, linked];
}

class ThemeState extends Equatable {
  static const defaults = (
    seed: Color(0xff2196f3),
    enabled: false,
    tint: .68,
    black: false,
  );
  final ThemeMode mode;
  final bool isDark, linked;
  final PaletteSettings light, dark;
  const ThemeState({
    this.mode = ThemeMode.system,
    this.isDark = false,
    this.linked = true,
    this.light = defaults,
    this.dark = defaults,
  });
  PaletteSettings get current => isDark ? dark : light;
  Color get accentColor => current.seed;
  bool get useAccent => current.enabled;
  ThemeData get themeData => InsanityTheme.resolve(isDark, current);
  @override
  List<Object?> get props => [mode, isDark, linked, light, dark];

  static bool resolveDark(ThemeMode mode) => switch (mode) {
    ThemeMode.system =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark,
    ThemeMode.dark => true,
    ThemeMode.light => false,
  };
  ThemeState withMode(ThemeMode next) => ThemeState(
    mode: next,
    isDark: resolveDark(next),
    linked: linked,
    light: light,
    dark: dark,
  );

  factory ThemeState.read(SharedPreferences prefs) {
    PaletteSettings readMode(String mode) => (
      seed: Color(
        prefs.getInt('accentColor.$mode') ??
            prefs.getInt('accentColor') ??
            defaults.seed.toARGB32(),
      ),
      enabled:
          prefs.getBool('useAccent.$mode') ??
          prefs.getBool('useAccent') ??
          false,
      tint: (prefs.getDouble('surfaceTint.$mode') ?? defaults.tint).clamp(
        0.0,
        1.0,
      ),
      black: prefs.getBool('amoledBlack') ?? false,
    );
    // No override means system. Existing explicit choices retain their meaning.
    final mode = switch (prefs.getBool('isDarkMode')) {
      null => ThemeMode.system,
      true => ThemeMode.dark,
      false => ThemeMode.light,
    };
    return ThemeState(
      mode: mode,
      isDark: resolveDark(mode),
      linked: prefs.getBool('linkPalettes') ?? true,
      light: readMode('light'),
      dark: readMode('dark'),
    );
  }
}

class ThemeBloc extends Bloc<ThemeEvent, ThemeState>
    with WidgetsBindingObserver {
  ThemeBloc({SharedPreferences? preferences})
    : super(
        preferences == null
            ? const ThemeState().withMode(ThemeMode.system)
            : ThemeState.read(preferences),
      ) {
    on<ThemeEvent>(
      _handle,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
    WidgetsBinding.instance.addObserver(this);
    if (preferences == null) add(LoadTheme());
  }

  @override
  void didChangePlatformBrightness() {
    if (!isClosed) add(_SystemBrightnessChanged());
  }

  @override
  Future<void> close() {
    WidgetsBinding.instance.removeObserver(this);
    return super.close();
  }

  Future<void> _handle(ThemeEvent event, Emitter<ThemeState> emit) async {
    if (event is _SystemBrightnessChanged) {
      if (state.mode == ThemeMode.system) {
        emit(state.withMode(ThemeMode.system));
      }
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (event is LoadTheme) {
      emit(ThemeState.read(prefs));
      return;
    }
    if (event is ToggleTheme || event is SetThemeMode) {
      final mode = event is SetThemeMode
          ? event.mode
          : (state.isDark ? ThemeMode.light : ThemeMode.dark);
      emit(state.withMode(mode));
      if (mode == ThemeMode.system) {
        await prefs.remove('isDarkMode');
      } else {
        await prefs.setBool('isDarkMode', mode == ThemeMode.dark);
      }
      return;
    }
    final prior = state.current;
    final linked = event is ApplyPalette ? event.linked : state.linked;
    final next = event is ApplyPalette
        ? event.settings
        : (
            seed: event is ChangeAccentColor ? event.color : prior.seed,
            enabled: event is ToggleAccent ? !prior.enabled : true,
            tint: prior.tint,
            black: prior.black,
          );
    PaletteSettings updated(PaletteSettings old, bool active) {
      if (!linked && !active) {
        return (
          seed: old.seed,
          enabled: old.enabled,
          tint: old.tint,
          black: next.black,
        );
      }
      return next;
    }

    emit(
      ThemeState(
        mode: state.mode,
        isDark: state.isDark,
        linked: linked,
        light: updated(state.light, !state.isDark),
        dark: updated(state.dark, state.isDark),
      ),
    );
    await prefs.setBool('linkPalettes', linked);
    await prefs.setBool('amoledBlack', next.black);
    for (final (mode, palette) in [
      ('light', state.light),
      ('dark', state.dark),
    ]) {
      await prefs.setInt('accentColor.$mode', palette.seed.toARGB32());
      await prefs.setBool('useAccent.$mode', palette.enabled);
      await prefs.setDouble('surfaceTint.$mode', palette.tint);
    }
    // Keep the previous picker compatible if the user goes back to an older build.
    await prefs.setInt('accentColor', next.seed.toARGB32());
    await prefs.setBool('useAccent', next.enabled);
  }
}
