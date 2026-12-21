import 'package:flutter/material.dart';
import '../Bloc/currency/exchange_rates.dart';
import '../Theme/app_type.dart';
import '../Widgets/Custom/custom_toggle.dart';
import '../Widgets/Custom/settings_panel.dart';

class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key, required this.rates});
  final ExchangeRates rates;
  @override
  State<SecurityPage> createState() => _SecurityState();
}

class _SecurityState extends State<SecurityPage> {
  @override
  void initState() {
    super.initState();
    widget.rates.load();
  }

  Future<void> change(bool value) async {
    final rates = widget.rates;
    if (!rates.ready || rates.saving) return;
    if (value) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          scrollable: true,
          title: const Text('Allow exchange rate downloads?'),
          content: const Text(
            'Only while Currency converter is open, Insanity can download a rate table from Frankfurter over HTTPS. The provider can see your IP address. Amounts, currency choices, transactions and SMS stay on this device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep offline'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Allow access'),
            ),
          ],
        ),
      );
      if (!mounted || yes != true) return;
    }
    await rates.setAllowed(value);
  }

  @override
  Widget build(BuildContext context) {
    final rates = widget.rates;
    return ListenableBuilder(
      listenable: rates,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 120),
        children: [
          const SettingsHeading('Currency converter'),
          SettingsPanel(
            children: [
              CustomToggle(
                leading: const SettingsIcon(Icons.public_rounded),
                title: const Text('Internet access'),
                subtitle: Text(
                  rates.allowed
                      ? 'Allowed for exchange rates'
                      : 'Off by default',
                ),
                value: rates.allowed,
                onChanged: change,
              ),
            ],
          ),
          if (rates.saving || !rates.ready && rates.accessError == null)
            const LinearProgressIndicator(),
          if (rates.accessError != null)
            Text(
              rates.accessError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SettingsHeading('When Insanity connects'),
          const Text(
            'Internet access is needed to download exchange rates. Opening the converter checks for saved rates first. If they are missing or at least 24 hours old, it requests an update. You can also refresh manually.',
            style: AppType.tileSubtitle,
          ),
          const SettingsHeading('What stays private'),
          const Text(
            'Insanity requests the same rate table for everyone. Conversion happens on your device. No amounts, favourites, account details or SMS are included in the request.',
            style: AppType.tileSubtitle,
          ),
          const SettingsHeading('Offline use'),
          const Text(
            'Turning this off stops exchange rate requests. Saved rates remain available offline. This switch is enforced by Insanity and does not change Android system permissions.',
            style: AppType.tileSubtitle,
          ),
        ],
      ),
    );
  }
}
