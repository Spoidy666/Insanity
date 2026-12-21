import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../Custom/custom_snackbar.dart';
import '../Custom/settings_panel.dart';

class BuyMeCoffeeCard extends StatelessWidget {
  const BuyMeCoffeeCard({super.key});

  Future<void> _open(BuildContext context) async {
    try {
      if (await launchUrl(
        Uri.parse('https://buymeacoffee.com/vaishnavjsg'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Exception {
      // A platform error and a missing browser use the same recovery message.
    }
    if (context.mounted) {
      CustomSnackbar.show(
        context,
        message: 'Could not open Buy Me a Coffee',
        type: SnackbarType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const SettingsIcon(Icons.local_cafe_outlined),
    title: const Text('Buy Me a Coffee'),
    subtitle: const Text('Support Spoidy on buymeacoffee.com'),
    trailing: const Icon(Icons.open_in_new_rounded, size: 19),
    onTap: () => _open(context),
  );
}
