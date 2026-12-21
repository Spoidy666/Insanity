import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../Bloc/currency/currency_cubit.dart';
import '../Bloc/currency/exchange_rates.dart';
import '../Theme/app_type.dart';
import '../Widgets/Custom/settings_panel.dart';

class CurrencyRatesTable extends StatelessWidget {
  const CurrencyRatesTable({
    super.key,
    required this.base,
    required this.rates,
    required this.onSelect,
  });
  final String base;
  final ExchangeRates rates;
  final void Function(String, String) onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final formatter = NumberFormat('#,##0.00####', 'en_US');
    final pairs = rates.pairs;
    return SettingsPanel(
      children: [
        ListTile(
          leading: const SettingsIcon(Icons.table_rows_outlined),
          title: Text('Rates for 1 $base', style: AppType.heading),
          subtitle: Text('Settings currency · ${currencyNames[base]}'),
          trailing: Icon(
            rates.showTable
                ? Icons.expand_less_rounded
                : Icons.expand_more_rounded,
          ),
          onTap: rates.ready ? rates.toggleTable : null,
        ),
        if (rates.showTable)
          for (final target in AppCurrency.values)
            if (target.code != base)
              Builder(
                builder: (_) {
                  final code = target.code;
                  final value = rates.book?.rate(base, code);
                  final saved = pairs.contains('$base/$code');
                  return Row(
                    key: ValueKey('rate-$base-$code'),
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => onSelect(base, code),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(code, style: AppType.tileTitle),
                                      Text(
                                        currencyNames[code]!,
                                        style: AppType.tileSubtitle.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 4,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      value == null
                                          ? '—'
                                          : formatter.format(value),
                                      style: AppType.heading.copyWith(
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '${saved ? 'Remove' : 'Save'} $base/$code',
                        icon: Icon(
                          saved
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: saved
                              ? colors.tertiary
                              : colors.onSurfaceVariant,
                          size: 21,
                        ),
                        onPressed: () => rates.togglePair(base, code),
                      ),
                    ],
                  );
                },
              ),
      ],
    );
  }
}
