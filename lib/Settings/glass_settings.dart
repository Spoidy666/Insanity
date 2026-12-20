import 'package:spring_autumn/Widgets/Custom/custom_toggle.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Widgets/Custom/settings_panel.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:spring_autumn/Theme/glass.dart';

class GlassSettingsPage extends StatelessWidget {
  const GlassSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 14),
            child: Text(
              'Glass effects may slow down older devices.',
              style: AppType.tileSubtitle,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CustomButtonOne(
              text: 'Preview notification',
              icon: Icons.notifications_none_rounded,
              onTap: () => CustomSnackbar.show(
                context,
                message: 'This is a sample notification.',
              ),
            ),
          ),
          ValueListenableBuilder<GlassConfig>(
            valueListenable: glassConfig,
            builder: (context, config, _) => SettingsPanel(
              children: [
                _buildToggle(
                  context,
                  icon: Iconsax.menu,
                  title: "Navigation Bar",
                  value: config.navbar,
                  onChanged: (val) {
                    final newConfig = config.copyWith(navbar: val);
                    glassConfig.value = newConfig;
                    saveGlassConfig(newConfig);
                  },
                ),

                _buildToggle(
                  context,
                  icon: Iconsax.add_circle,
                  title: "Floating Button",
                  value: config.fab,
                  onChanged: (val) {
                    final newConfig = config.copyWith(fab: val);
                    glassConfig.value = newConfig;
                    saveGlassConfig(newConfig);
                  },
                ),

                _buildToggle(
                  context,
                  icon: Iconsax.mouse,
                  title: "Buttons",
                  value: config.button,
                  onChanged: (val) {
                    final newConfig = config.copyWith(button: val);
                    glassConfig.value = newConfig;
                    saveGlassConfig(newConfig);
                  },
                ),

                _buildToggle(
                  context,
                  icon: Iconsax.notification,
                  title: "Snackbars",
                  value: config.snackbar,
                  onChanged: (val) {
                    final newConfig = config.copyWith(snackbar: val);
                    glassConfig.value = newConfig;
                    saveGlassConfig(newConfig);
                  },
                ),

                _buildToggle(
                  context,
                  icon: Iconsax.menu_1,
                  title: "Drawer",
                  value: config.drawer,
                  onChanged: (val) {
                    final newConfig = config.copyWith(drawer: val);
                    glassConfig.value = newConfig;
                    saveGlassConfig(newConfig);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggle(
    BuildContext context, {
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return CustomToggle(
      leading: SettingsIcon(icon),
      title: Text(title),
      value: value,
      onChanged: onChanged,
    );
  }
}
