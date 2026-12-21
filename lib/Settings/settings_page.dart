import '../Widgets/sms_review_alerts.dart';
import 'package:spring_autumn/Widgets/Transaction/category_icons.dart';
import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Widgets/Custom/settings_panel.dart';
import 'package:spring_autumn/Widgets/Custom/choice_sheet.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax/iconsax.dart';
import 'package:spring_autumn/Bloc/profile/profile_cubit.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_event.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Database/database_helper.dart';
import 'package:spring_autumn/Pages/main_page.dart';
import 'package:spring_autumn/Settings/edit_profile_sheet.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';
import 'package:spring_autumn/Widgets/currency_selector_tile.dart';
import 'package:spring_autumn/Widgets/Custom/custom_primary_text.dart';
import 'package:spring_autumn/Widgets/default_payment_method.dart';
import 'package:spring_autumn/Widgets/import_export/import_export.dart';
import 'package:spring_autumn/Widgets/Custom/custom_scroll_physics.dart';

class SettingsPage extends StatelessWidget {
  final void Function(OverlayPage page)? onOverlayNavigate;
  const SettingsPage({super.key, this.onOverlayNavigate});

  @override
  Widget build(BuildContext context) {
    final pending = SmsReviewCount.of(context);
    return Scaffold(
      body: SingleChildScrollView(
        physics: BouncingScrollPhysicsModified(),
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SettingsHeading('Personal Information'),
            BlocBuilder<ProfileCubit, ProfileModel>(
              builder: (context, profile) {
                final name = profile.name.trim();
                return SettingsPanel(
                  children: [
                    ListTile(
                      minTileHeight: 76,
                      leading: CircleAvatar(
                        radius: 22,
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.tertiary.withValues(alpha: .12),
                        backgroundImage: profile.imagePath == null
                            ? null
                            : FileImage(File(profile.imagePath!)),
                        child: profile.imagePath == null
                            ? Text(
                                name.isEmpty
                                    ? '?'
                                    : name.characters.first.toUpperCase(),
                                style: AppType.heading.copyWith(
                                  color: Theme.of(context).colorScheme.tertiary,
                                ),
                              )
                            : null,
                      ),
                      title: Text(profile.name, style: AppType.heading),
                      trailing: const Icon(Iconsax.edit, size: 20),
                      onTap: () => showModalBottomSheet(
                        context: context,
                        sheetAnimationStyle: Motion.sheet(context),
                        isScrollControlled: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(
                              context.settings.number(Option.corners),
                            ),
                          ),
                        ),
                        builder: (_) => const EditProfileSheet(),
                      ),
                    ),
                    SettingsRow(
                      icon: Iconsax.sms,
                      title: 'Email',
                      value: profile.email,
                    ),
                    SettingsRow(
                      icon: Iconsax.call,
                      title: 'Phone',
                      value: profile.phone,
                    ),
                  ],
                );
              },
            ),
            const SettingsHeading('Preferences'),
            SettingsPanel(
              children: [
                const CurrencySelectorTile(),
                SettingsRow(
                  icon: Icons.shield_outlined,
                  title: 'Security',
                  onTap: () => onOverlayNavigate?.call(OverlayPage.security),
                ),
                if (Platform.isAndroid)
                  ListTile(
                    title: const Text('SMS Entry'),
                    leading: const SettingsIcon(Icons.sms_outlined),
                    subtitle: pending == 0
                        ? null
                        : const Text('Pending review'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (pending > 0)
                          Badge.count(
                            count: pending,
                            backgroundColor: const Color(0xffc62828),
                            textColor: Colors.white,
                          ),
                        const Icon(Icons.chevron_right_rounded, size: 20),
                      ],
                    ),
                    onTap: () => onOverlayNavigate?.call(OverlayPage.sms),
                  ),
                SettingsRow(
                  title: 'Notifications and reminders',
                  icon: Icons.notifications_none_rounded,
                  onTap: () =>
                      onOverlayNavigate?.call(OverlayPage.notifications),
                ),

                SettingsRow(
                  icon: Iconsax.designtools,
                  title: 'Customization',
                  onTap: () =>
                      onOverlayNavigate?.call(OverlayPage.customization),
                ),
                SettingsRow(
                  icon: Iconsax.card,
                  title: "Default Payment Method",
                  onTap: () => chooseDefaultMethod(context),
                ),
              ],
            ),
            const SettingsHeading('Categories'),
            SettingsPanel(
              children: [
                SettingsRow(
                  icon: Icons.category_outlined,
                  title: 'Category icons',
                  onTap: () => manageCategoryIcons(context),
                ),
                SettingsRow(
                  danger: true,
                  icon: Iconsax.box_remove,
                  title: "Delete Category",
                  onTap: () => _showDeleteCategoryPopup(context),
                ),
              ],
            ),
            const SettingsHeading('Data and app'),
            SettingsPanel(
              children: [
                SettingsRow(
                  icon: Iconsax.import_1,
                  title: "Import",
                  onTap: () => showImportCsvDialog(context),
                ),
                SettingsRow(
                  icon: Iconsax.export_1,
                  title: "Export",
                  onTap: () => exportTransactionsToCsv(context),
                ),

                SettingsRow(
                  icon: Iconsax.info_circle,
                  title: "About",

                  onTap: () => onOverlayNavigate?.call(OverlayPage.about),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

void _showDeleteCategoryPopup(BuildContext context) async {
  final categories = await entryCategories();
  if (!context.mounted) return;

  String? selectedCategoryId;

  showModalBottomSheet(
    context: context,
    sheetAnimationStyle: Motion.sheet(context),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(context.settings.number(Option.corners)),
      ),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Delete Category?",
                    style: TextStyle(
                      fontSize: AppType.section,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),
                  CustomPrimaryText(
                    text:
                        "All transactions under this category will also be deleted.",
                    size: AppType.label,
                  ),

                  const SizedBox(height: 20),

                  ChoiceField<String>(
                    title: 'Select category',
                    value: selectedCategoryId,
                    choices: {
                      for (final cat in categories)
                        cat['id'] as String: cat['name'] as String,
                    },
                    onChanged: (value) =>
                        setState(() => selectedCategoryId = value),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: CustomButtonOne(
                          type: ButtonType.secondary,
                          text: "Cancel",
                          onTap: () {
                            Navigator.pop(context);
                          },
                        ),
                      ),

                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomButtonOne(
                          text: "Delete",
                          type: ButtonType.danger,
                          onTap: selectedCategoryId == null
                              ? () {
                                  CustomSnackbar.show(
                                    context,
                                    message:
                                        "Please select a category to delete",
                                    top: true,
                                  );
                                }
                              : () async {
                                  final bloc = context.read<TransactionBloc>();
                                  try {
                                    await deleteCategory(selectedCategoryId!);
                                  } on MoneyError catch (e) {
                                    if (context.mounted)
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.message)),
                                      );
                                    return;
                                  }
                                  if (!bloc.isClosed) {
                                    bloc.add(const LoadTransactions());
                                  }
                                  if (!context.mounted) return;

                                  Navigator.pop(context);
                                  CustomSnackbar.show(
                                    context,
                                    message: "Category deleted successfully",
                                    type: SnackbarType.success,
                                  );
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
