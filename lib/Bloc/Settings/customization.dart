import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Section { appearance, home, tiles, groups, gestures, charts }

const actions = ['Edit', 'Delete', 'Details', 'Select', 'None'];

enum Option {
  corners(Section.appearance, 'Corner roundness', 13, [], 28),
  speed(Section.appearance, 'Animation speed', 'Normal', [
    'Slow',
    'Normal',
    'Fast',
  ]),
  balance(Section.home, 'Balance style', 'Modern', ['Modern', 'Plain']),
  funds(Section.home, 'Main balance', 'Available', ['Available', 'Total']),
  allocation(Section.home, 'Show savings split', true),
  monthly(Section.home, 'Monthly income and expenses', true),
  insights(Section.home, 'Quick insights', false),
  breakdown(Section.home, 'Payment breakdown', 'Expandable', [
    'Expandable',
    'Always visible',
    'Hidden',
  ]),
  breakdownSource(Section.home, 'Breakdown by', 'Payment method', [
    'Payment method',
    'Account',
  ]),
  private(Section.home, 'Hide balance on startup', false),
  period(Section.home, 'Default transaction period', 'Smart monthly', [
    'Smart monthly',
    'Current month',
    'All time',
  ]),
  filters(Section.home, 'Transaction filters', true),
  search(Section.home, 'Search button', true),
  style(Section.tiles, 'Tile style', 'Grouped', [
    'Grouped',
    'Individual',
    'Minimal',
  ]),
  size(Section.tiles, 'Tile size', 'Normal', [
    'Compact',
    'Normal',
    'Comfortable',
  ]),
  icons(Section.tiles, 'Category icons', true),
  shape(Section.tiles, 'Icon shape', 'Circle', [
    'Circle',
    'Rounded square',
    'Square',
  ]),
  color(Section.tiles, 'Icon color', 'Category', [
    'Category',
    'Accent',
    'Monochrome',
  ]),
  subtitle(Section.tiles, 'Subtitle', 'Category + method', [
    'Category + method',
    'Category',
    'Payment method',
    'Date',
    'Date + method',
    'None',
  ]),
  amounts(Section.tiles, 'Amount color', 'Red / green', [
    'Red / green',
    'Monochrome',
  ]),
  signs(Section.tiles, 'Amount signs', false),
  dividers(Section.tiles, 'Dividers', true),
  radius(Section.tiles, 'Tile corner radius', 13, [], 28),
  spacing(Section.tiles, 'Tile spacing', 0, [], 12),
  grouping(Section.groups, 'Group by', 'Month', ['Day', 'Month', 'None']),
  dailyNet(Section.groups, 'Daily net amount', true),
  monthlyNet(Section.groups, 'Monthly net amount', true),
  relative(Section.groups, 'Relative dates', true),
  collapse(Section.groups, 'Collapsible groups', true),
  showCharts(Section.charts, 'Charts on Wallet and Expenses', true),
  defaultChart(Section.charts, 'Default chart', 'Donut', [
    'Donut',
    'Bars',
    'Line',
  ]),
  percentages(Section.charts, 'Show percentages', false),
  thickness(Section.charts, 'Donut thickness', 'Regular', [
    'Slim',
    'Regular',
    'Bold',
  ]),
  palette(Section.charts, 'Chart colors', 'Orchard', [
    'Orchard',
    'Coastal',
    'Earth',
  ]),
  animateCharts(Section.charts, 'Chart animations', true),
  graphLayout(Section.charts, 'Graph layout', ''),
  left(Section.gestures, 'Swipe left', 'Delete', actions),
  right(Section.gestures, 'Swipe right', 'Edit', actions),
  hold(Section.gestures, 'Long press', 'Select', actions),
  haptics(Section.gestures, 'Haptic feedback', true);

  const Option(
    this.section,
    this.label,
    this.initial, [
    this.choices = const [],
    this.maximum = 0,
  ]);
  final Section section;
  final String label;
  final Object initial;
  final List<String> choices;
  final int maximum;
  bool accepts(Object? v) => this == Option.graphLayout
      ? v is String
      : initial is bool
      ? v is bool
      : initial is int
      ? v is int && v >= 0 && v <= maximum
      : choices.contains(v);
}

@immutable
class Customization {
  const Customization([this._values = const {}]);
  final Map<Option, Object> _values;
  Object operator [](Option key) => _values[key] ?? key.initial;
  bool enabled(Option key) => this[key] == true;
  double number(Option key) => (this[key] as num).toDouble();
  double get speed => switch (this[Option.speed]) {
    'Fast' => .7,
    'Slow' => 1.35,
    _ => 1.0,
  };
  double get tileHeight => switch (this[Option.size]) {
    'Compact' => 60,
    'Comfortable' => 86,
    _ => 74,
  };
  EdgeInsets tileMargin(bool last) => EdgeInsets.fromLTRB(
    12,
    0,
    12,
    (last
            ? 8
            : this[Option.style] == 'Individual'
            ? 5
            : 0) +
        number(Option.spacing),
  );

  bool shows(Option o) => switch (o) {
    Option.graphLayout => false,
    Option.shape || Option.color => enabled(Option.icons),
    Option.radius => this[Option.style] != 'Minimal',
    Option.dividers => this[Option.style] != 'Individual',
    Option.dailyNet || Option.relative => this[Option.grouping] == 'Day',
    Option.monthlyNet || Option.collapse => this[Option.grouping] != 'None',
    _ => true,
  };

  Customization section(Section section) => Customization({
    for (final e in _values.entries)
      if (e.key.section == section) e.key: e.value,
    if (section == Section.tiles && !_values.containsKey(Option.radius))
      Option.radius: this[Option.corners],
  });
  @override
  bool operator ==(Object other) =>
      other is Customization && mapEquals(_values, other._values);
  @override
  int get hashCode => Object.hashAllUnordered(
    _values.entries.map((e) => Object.hash(e.key, e.value)),
  );
  factory Customization.load(SharedPreferences? prefs) {
    final raw = prefs?.get(CustomizationCubit.key);
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map)
          return Customization({
            for (final o in Option.values)
              if (o.accepts(decoded[o.name])) o: decoded[o.name] as Object,
          });
      } on FormatException {
        return const Customization();
      }
    }
    return const Customization();
  }
}

class CustomizationCubit extends Cubit<Customization> {
  static const key = 'customization.v1';
  final SharedPreferences? preferences;
  CustomizationCubit(this.preferences) : super(Customization.load(preferences));
  void update(Option option, Object value, {bool save = true}) {
    if (!option.accepts(value)) return;
    emit(
      Customization({
        ...state._values,
        option: value,
        if (option == Option.corners) Option.radius: value,
      }),
    );
    if (save) persist();
  }

  Future<void> persist() async {
    await preferences?.setString(
      key,
      jsonEncode({for (final e in state._values.entries) e.key.name: e.value}),
    );
  }

  void reset([Section? section]) {
    emit(
      Customization({
        for (final e in state._values.entries)
          if (section != null &&
              e.key.section != section &&
              !(section == Section.appearance && e.key == Option.radius))
            e.key: e.value,
      }),
    );
    persist();
  }
}

extension CustomSettings on BuildContext {
  Customization watchSection(Section section) =>
      select<CustomizationCubit?, Customization>(
        (c) => c?.state.section(section) ?? const Customization(),
      );
  Customization get settings =>
      read<CustomizationCubit?>()?.state ?? const Customization();
  double get panelRadius => select<CustomizationCubit?, double>(
    (c) => c?.state.number(Option.corners) ?? 13,
  );
}
