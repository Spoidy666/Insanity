import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:spring_autumn/Widgets/Cards/coffee.dart';
import 'package:spring_autumn/Widgets/Custom/custom_bold_text.dart';
import 'package:spring_autumn/Widgets/Custom/custom_primary_text.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:spring_autumn/Widgets/Custom/custom_scroll_physics.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysicsModified(),
        slivers: [
          SliverToBoxAdapter(child: AboutContainer()),
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverToBoxAdapter(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(context.panelRadius),
                  color: Theme.of(context).colorScheme.surfaceContainer,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.tertiary,
                          child: const Icon(Iconsax.user),
                        ),
                        const SizedBox(width: 14),

                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            CustomPrimaryText(
                              text: "Developer",
                              size: AppType.body,
                            ),
                            CustomBoldText(
                              text: "Spoidy",
                              size: AppType.section,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: BuyMeCoffeeCard(
                onTap: () async {
                  final url = Uri.parse("https://buymeacoffee.com/vaishnavjsg");

                  if (!await launchUrl(
                    url,
                    mode: LaunchMode.externalApplication,
                  )) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Could not open link")),
                    );
                    CustomSnackbar.show(
                      context,
                      message: "Could not open link",
                      type: SnackbarType.error,
                    );
                  }
                },
              ),
            ),
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }
}

class AboutContainer extends StatefulWidget {
  const AboutContainer({super.key});

  @override
  State<AboutContainer> createState() => _AboutContainerState();
}

class _AboutContainerState extends State<AboutContainer> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    setState(() {
      _version = info.version;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.panelRadius),
          color: Theme.of(context).colorScheme.surfaceContainer,
        ),
        child: Column(
          children: [
            const SizedBox(height: 20),
            const CircleAvatar(
              radius: 30,
              backgroundImage: AssetImage('assets/icon/app_icon.webp'),
            ),
            const SizedBox(height: 8),
            const CustomBoldText(text: "Insanity", size: AppType.title),
            const SizedBox(height: 4),
            CustomPrimaryText(
              text: _version.isEmpty
                  ? "Loading version..."
                  : "Version $_version",
              size: AppType.caption,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
