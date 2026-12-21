import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../Bloc/currency/currency_cubit.dart';
import '../Bloc/currency/exchange_rates.dart';
import '../Bloc/Settings/customization.dart';
import '../Theme/app_type.dart';
import '../Theme/motion.dart';
import '../Theme/theme.dart';
import '../Widgets/conversion_card.dart';
import '../Widgets/currency_rates_table.dart';
import '../Widgets/Custom/settings_panel.dart';
import '../Widgets/currency_picker.dart';

// Treat a pasted grouped amount as a single edit. Reject ambiguous grouping
// instead of interpreting a thousands separator as a decimal point.
class ConversionAmountFormatter extends TextInputFormatter {
  const ConversionAmountFormatter();
  static final grouped = RegExp(
    r'^(?:\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})+,\d{3})(?:\.\d{0,8})?$',
  );
  static final plain = RegExp(r'^\d{0,14}(?:\.\d{0,8})?$');
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    final inserted =
        text.length -
        oldValue.text.length +
        (oldValue.selection.isValid
            ? oldValue.selection.end - oldValue.selection.start
            : 0);
    final normalized = inserted > 1 && grouped.hasMatch(text)
        ? text.replaceAll(',', '')
        : text.replaceAll(',', '.');
    if (!plain.hasMatch(normalized)) return oldValue;
    if (text == normalized) return newValue;
    return TextEditingValue(
      text: normalized,
      selection: TextSelection.collapsed(offset: normalized.length),
    );
  }
}

class ConverterPage extends StatefulWidget {
  const ConverterPage({
    super.key,
    required this.rates,
    required this.openSecurity,
  });
  final ExchangeRates rates;
  final VoidCallback openSecurity;
  @override
  State<ConverterPage> createState() => _ConverterState();
}

class _ConverterState extends State<ConverterPage> with WidgetsBindingObserver {
  final scroll = ScrollController();
  final input = TextEditingController(text: '1');
  late String from, to;
  bool active = false;
  bool resumed =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  bool get visible => active && resumed;
  ExchangeRates get rates => widget.rates;

  @override
  void initState() {
    super.initState();
    from = context.read<CurrencyCubit>().state.code;
    to = from == 'USD' ? 'INR' : 'USD';
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MotionPages keeps covered overlays mounted with tickers disabled.
    final enabled = TickerMode.valuesOf(context).enabled;
    if (active != enabled) {
      active = enabled;
      visibilityChanged();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    resumed = state == AppLifecycleState.resumed;
    visibilityChanged();
  }

  void visibilityChanged() {
    if (!visible) {
      rates.leave();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && visible) rates.enter();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    rates.leave();
    scroll.dispose();
    input.dispose();
    super.dispose();
  }

  void select(String a, String b) {
    setState(() {
      from = a;
      to = b;
    });
  }

  Future<void> pick(bool source) async {
    FocusScope.of(context).unfocus();
    final code = await pickCurrency(
      context,
      source ? from : to,
      source ? 'Convert from' : 'Convert to',
    );
    if (!mounted || code == null) return;
    if (code == (source ? to : from)) {
      select(to, from);
    } else {
      select(source ? code : from, source ? to : code);
    }
  }

  void recall(String a, String b) {
    FocusScope.of(context).unfocus();
    select(a, b);
    if (scroll.hasClients) {
      scroll.animateTo(
        0,
        duration: Motion.time(context, 240),
        curve: Motion.ease,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = context.watch<CurrencyCubit>().state.code;
    return ListenableBuilder(
      listenable: rates,
      builder: (context, _) {
        final c = Theme.of(context).colorScheme;
        final rate = rates.book?.rate(from, to);
        final pairs = rates.pairs;
        final book = rates.book;
        return ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 130),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            ConversionCard(
              from: from,
              to: to,
              input: input,
              rate: rate,
              formatter: const ConversionAmountFormatter(),
              saved: pairs.contains('$from/$to'),
              onStar: rates.ready ? () => rates.togglePair(from, to) : null,
              onSwap: () => select(to, from),
              onPick: pick,
            ),
            if (pairs.isNotEmpty) ...[
              const SettingsHeading('Favourites'),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 8,
                  children: [
                    for (final pair in pairs)
                      _SavedPair(
                        pair: pair,
                        selected: pair == '$from/$to',
                        onTap: () =>
                            recall(pair.split('/').first, pair.split('/').last),
                      ),
                  ],
                ),
              ),
            ] else
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 10, 4, 0),
                child: Text(
                  'Tap the star to save a currency pair.',
                  style: AppType.tileSubtitle,
                ),
              ),
            if (rates.loading) const LinearProgressIndicator(),
            if (rates.error != null || rates.accessError != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  rates.accessError ?? rates.error!,
                  style: AppType.tileSubtitle.copyWith(color: c.error),
                ),
              ),
            if (book != null || rates.allowed)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 0, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            book == null
                                ? 'Frankfurter reference rates'
                                : rate == null
                                ? 'Rate unavailable for this pair'
                                : _dates(book, from, to),
                            style: AppType.tileTitle,
                          ),
                          if (book != null)
                            Text(
                              'Downloaded ${DateFormat.yMMMd().add_jm().format(book.checked)}',
                              style: AppType.tileSubtitle.copyWith(
                                color: c.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (rates.allowed)
                      IconButton(
                        tooltip: 'Refresh rates',
                        onPressed: rates.loading ? null : rates.refresh,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            if (rates.ready && !rates.allowed)
              SettingsPanel(
                children: [
                  ListTile(
                    leading: const SettingsIcon(Icons.lock_outline),
                    title: const Text('Internet access is off'),
                    subtitle: Text(
                      rates.book == null
                          ? 'Allow rate downloads in Security to get started.'
                          : 'Using saved rates offline. Manage access in Security.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: widget.openSecurity,
                  ),
                ],
              ),
            if (book != null) ...[
              const SizedBox(height: 6),
              CurrencyRatesTable(base: base, rates: rates, onSelect: recall),
            ],
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 12, 4, 0),
              child: Text(
                'Frankfurter reference rates. Bank rates and fees may differ. Conversions do not change your accounts.',
                style: AppType.tileSubtitle,
              ),
            ),
          ],
        );
      },
    );
  }

  static String _dates(RateBook book, String a, String b) {
    final dates = {
      for (final code in [a, b])
        if (book.date(code) != null)
          code: DateFormat.yMMMd().format(DateTime.parse(book.date(code)!)),
    };
    if (dates.values.toSet().length == 1) {
      return 'Rate date · ${dates.values.first}';
    }
    return dates.entries.map((e) => '${e.key} · ${e.value}').join('  /  ');
  }
}

class _SavedPair extends StatelessWidget {
  const _SavedPair({
    required this.pair,
    required this.selected,
    required this.onTap,
  });
  final String pair;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final bg = selected ? c.tertiary : c.surfaceContainer;
    final ink = selected ? monochromeOn(bg) : c.onSurface;
    final codes = pair.split('/');
    final style = AppType.tileTitle.copyWith(color: ink);
    return Semantics(
      label: '${codes.first} to ${codes.last}',
      excludeSemantics: true,
      onTap: onTap,
      selected: selected,
      button: true,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(context.panelRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.star_rounded, size: 17, color: ink),
                const SizedBox(width: 7),
                Text(codes.first, style: style),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: ink,
                  ),
                ),
                Text(codes.last, style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
