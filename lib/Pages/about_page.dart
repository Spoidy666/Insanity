import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../Bloc/Settings/customization.dart';
import '../Theme/app_type.dart';
import '../Widgets/Cards/coffee.dart';
import '../Widgets/Custom/custom_scroll_physics.dart';
import '../Widgets/Custom/settings_panel.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({
    super.key,
    required this.openSecurity,
    required this.openSms,
  });
  final VoidCallback openSecurity;
  final VoidCallback openSms;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  late final _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysicsModified(),
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FutureBuilder(
                future: _info,
                builder: (context, snapshot) {
                  final info = snapshot.data;
                  return _AppHeader(
                    version: info == null
                        ? (snapshot.hasError
                              ? 'Version unavailable'
                              : 'Loading version…')
                        : 'Version ${info.version}${info.buildNumber.isEmpty ? "" : "  ·  Build ${info.buildNumber}"}',
                  );
                },
              ),
              const SettingsHeading('Your data'),
              SettingsPanel(
                children: [
                  const ListTile(
                    leading: SettingsIcon(Icons.storage_rounded),
                    title: Text('Local storage'),
                    subtitle: Text(
                      'Transactions are stored on this device. Use Export in Settings to save a CSV copy before uninstalling.',
                    ),
                  ),
                  if (Platform.isAndroid)
                    ListTile(
                      leading: const SettingsIcon(Icons.sms_outlined),
                      title: const Text('SMS Entry'),
                      subtitle: const Text(
                        'With permission, Insanity checks incoming SMS on this device for transaction alerts. Choose how entries are saved.',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.openSms,
                    ),
                  ListTile(
                    leading: const SettingsIcon(Icons.public_rounded),
                    title: const Text('Exchange rates'),
                    subtitle: const Text(
                      'Internet access is off by default. If enabled, the converter fetches rates from Frankfurter only while open. Amounts stay on this device.',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: widget.openSecurity,
                  ),
                ],
              ),
              const SettingsHeading('Credits & support'),
              SettingsPanel(
                children: [
                  const SettingsRow(
                    icon: Icons.code_rounded,
                    title: 'Developer',
                    value: 'Spoidy',
                  ),
                  SettingsRow(
                    icon: Icons.article_outlined,
                    title: 'Open-source licences',
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'Insanity',
                      applicationIcon: const _AppIcon(),
                    ),
                  ),
                  const BuyMeCoffeeCard(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppHeader extends StatelessWidget {
  const _AppHeader({required this.version});
  final String version;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.panelRadius),
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 1.2,
          colors: [
            Color.alphaBlend(
              c.tertiary.withValues(alpha: .16),
              c.surfaceContainer,
            ),
            c.surfaceContainer,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        child: Column(
          children: [
            const _AppIcon(),
            const SizedBox(height: 10),
            Text(
              'Insanity',
              style: AppType.heading.copyWith(fontSize: 26, color: c.onSurface),
            ),
            const SizedBox(height: 4),

            DecoratedBox(
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: c.tertiary.withValues(alpha: .08),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Text(
                  version,
                  textAlign: TextAlign.center,
                  style: AppType.tileSubtitle.copyWith(
                    color: c.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon();
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: Image.asset(
      'assets/icon/app_icon.webp',
      width: 68,
      height: 68,
      excludeFromSemantics: true,
    ),
  );
}
