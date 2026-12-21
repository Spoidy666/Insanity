import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../Bloc/Settings/customization.dart';
import '../Bloc/currency/exchange_rates.dart';
import '../Theme/app_type.dart';
import '../Theme/theme.dart';

class ConversionCard extends StatelessWidget {
  const ConversionCard({
    super.key,
    required this.from,
    required this.to,
    required this.input,
    required this.formatter,
    required this.rate,
    required this.saved,
    required this.onStar,
    required this.onSwap,
    required this.onPick,
  });
  final String from, to;
  final TextEditingController input;
  final TextInputFormatter formatter;
  final double? rate;
  final bool saved;
  final VoidCallback? onStar;
  final VoidCallback onSwap;
  final ValueChanged<bool> onPick;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final format = NumberFormat.currency(
      locale: to == 'INR' ? 'en_IN' : 'en_US',
      name: to,
      symbol: '',
    );
    final number = AppType.pageTitle.copyWith(
      fontSize: 32,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Material(
      color: c.surfaceContainer,
      borderRadius: BorderRadius.circular(context.panelRadius),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CurrencySelector(
                  code: from,
                  label: 'From',
                  onTap: () => onPick(true),
                ),
                TextField(
                  controller: input,
                  style: number.copyWith(color: c.onSurface),
                  cursorColor: c.tertiary,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  onTap: () {
                    if (input.text == '1') {
                      input.selection = const TextSelection(
                        baseOffset: 0,
                        extentOffset: 1,
                      );
                    }
                  },
                  inputFormatters: [formatter],
                  decoration: InputDecoration.collapsed(hintText: '0').copyWith(
                    suffixIcon: IconButton(
                      tooltip: 'Clear amount',
                      onPressed: input.clear,
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(child: Divider(color: c.outlineVariant)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: c.tertiary,
                          foregroundColor: monochromeOn(c.tertiary),
                          minimumSize: const Size.square(48),
                        ),
                        tooltip: 'Swap currencies',
                        onPressed: onSwap,
                        icon: const Icon(Icons.swap_vert_rounded),
                      ),
                    ),
                    Expanded(child: Divider(color: c.outlineVariant)),
                  ],
                ),
                _CurrencySelector(
                  code: to,
                  label: 'To',
                  onTap: () => onPick(false),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: input,
                  builder: (_, value, _) {
                    final amount = double.tryParse(value.text);
                    final result = amount == null || rate == null
                        ? null
                        : amount * rate!;
                    final tiny =
                        result != null &&
                        result > 0 &&
                        result <
                            1 /
                                [1, 10, 100, 1000, 10000][format
                                    .maximumFractionDigits
                                    .clamp(0, 4)];
                    return Semantics(
                      liveRegion: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          result == null
                              ? '—'
                              : tiny
                              ? result.toStringAsPrecision(4)
                              : format.format(result),
                          style: number.copyWith(color: c.tertiary),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          ColoredBox(
            color: c.tertiary.withValues(alpha: .065),
            child: Padding(
              padding: const EdgeInsets.only(left: 16, right: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rate == null
                          ? '$from → $to'
                          : '1 $from = ${NumberFormat('0.########', 'en_US').format(rate)} $to',
                      style: AppType.tileTitle,
                    ),
                  ),
                  IconButton(
                    tooltip: saved ? 'Remove favourite' : 'Save favourite',
                    onPressed: onStar,
                    icon: Icon(
                      saved ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: c.tertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencySelector extends StatelessWidget {
  const _CurrencySelector({
    required this.code,
    required this.label,
    required this.onTap,
  });
  final String code, label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.panelRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppType.tileSubtitle.copyWith(
                      color: c.onSurfaceVariant,
                    ),
                  ),
                  Text(currencyNames[code]!, style: AppType.tileTitle),
                ],
              ),
            ),
            const SizedBox(width: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(context.panelRadius),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      code,
                      style: AppType.heading.copyWith(color: c.tertiary),
                    ),
                    Icon(Icons.expand_more_rounded, color: c.tertiary),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
