import 'package:flutter/material.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Theme/app_type.dart';
import '../../Theme/theme.dart';

class CategoryBadge extends StatelessWidget {
  const CategoryBadge({
    super.key,
    required this.name,
    required this.options,
    this.selected = false,
    this.iconKey,
    required this.size,
  });
  final String name;
  final String? iconKey;
  final Customization options;
  final bool selected;
  final double size;
  static const icons = {
    'food': Icons.restaurant_rounded,
    'coffee': Icons.local_cafe_rounded,
    'travel': Icons.directions_bus_rounded,
    'transport': Icons.directions_car_rounded,
    'fuel': Icons.local_gas_station_rounded,
    'shopping': Icons.shopping_bag_rounded,
    'grocer': Icons.local_grocery_store_rounded,
    'health': Icons.favorite_rounded,
    'medical': Icons.local_hospital_rounded,
    'rent': Icons.home_rounded,
    'bill': Icons.receipt_long_rounded,
    'salary': Icons.work_rounded,
    'income': Icons.account_balance_wallet_rounded,
    'entertain': Icons.movie_rounded,
    'education': Icons.school_rounded,
    'gift': Icons.card_giftcard_rounded,
  };
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final key = name.trim().toLowerCase();
    final match = icons[iconKey];
    final hue = key.codeUnits.fold<int>(0, (v, u) => (v * 31 + u) % 360);
    final color = switch (options[Option.color]) {
      'Accent' => c.tertiary,
      'Monochrome' => c.onSurface,
      _ => HSLColor.fromAHSL(
        1,
        hue.toDouble(),
        .64,
        c.brightness == Brightness.dark ? .73 : .34,
      ).toColor(),
    };
    final radius = switch (options[Option.shape]) {
      'Circle' => size / 2,
      'Square' => 0.0,
      _ => size * .32,
    };
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.tertiary : color.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: selected
            ? Icon(Icons.check_rounded, color: monochromeOn(c.tertiary))
            : match == null
            ? Text(
                key.isEmpty ? '?' : key.characters.first.toUpperCase(),
                style: AppType.heading.copyWith(color: color),
              )
            : Icon(match, color: color, size: size * .53),
      ),
    );
  }
}
