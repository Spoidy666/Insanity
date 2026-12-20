import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FontSizeCubit extends Cubit<double> {
  static const minimum = 85.0, maximum = 120.0;
  static const _key = 'font_size_percent';
  final SharedPreferences? preferences;

  FontSizeCubit([this.preferences])
    : super(
        (preferences?.getDouble(_key) ?? 100.0)
            .clamp(minimum, maximum)
            .toDouble(),
      );

  void update(double value) => emit(value.clamp(minimum, maximum).toDouble());
  Future<void> save(double value) async {
    update(value);
    await preferences?.setDouble(_key, state);
  }
}

class AppTextScaler extends TextScaler {
  const AppTextScaler(this.system, this.factor);
  final TextScaler system;
  final double factor;
  @override
  double scale(double fontSize) => system.scale(fontSize) * factor;
  @override
  double get textScaleFactor => scale(14) / 14;
  @override
  bool operator ==(Object other) =>
      other is AppTextScaler &&
      other.system == system &&
      other.factor == factor;
  @override
  int get hashCode => Object.hash(system, factor);
}
