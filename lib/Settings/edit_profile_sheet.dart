import 'package:spring_autumn/Theme/app_type.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax/iconsax.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spring_autumn/Bloc/profile/profile_cubit.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';
import 'package:spring_autumn/Widgets/Custom/custom_text_field.dart';

class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({super.key});

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final profile = context.read<ProfileCubit>().state;

    final pName = profile.name.trim().toLowerCase();
    nameController.text = (pName == "name" || pName == "your name")
        ? ""
        : profile.name;

    final pEmail = profile.email.trim().toLowerCase();
    emailController.text = (pEmail == "youremail@gmail.com")
        ? ""
        : profile.email;

    final pPhone = profile.phone.trim().toLowerCase();
    phoneController.text = (pPhone == "xxxxxxxxxx") ? "" : profile.phone;
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: Motion.time(context, 130),
        curve: Motion.ease,
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: SizedBox(
                  width: 40,
                  height: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.grey,
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Edit Profile',
                style: TextStyle(
                  fontSize: AppType.section,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              Center(
                child: BlocBuilder<ProfileCubit, ProfileModel>(
                  builder: (context, profile) {
                    return Center(
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          CircleAvatar(
                            radius: 45,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.secondary.withValues(alpha: 0.25),
                            backgroundImage: profile.imagePath != null
                                ? FileImage(File(profile.imagePath!))
                                : null,
                            child: profile.imagePath == null
                                ? Text(
                                    (profile.name != null &&
                                            profile.name!.trim().isNotEmpty)
                                        ? profile.name!.trim()[0].toUpperCase()
                                        : "?",
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.tertiary,
                                    ),
                                  )
                                : null,
                          ),
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.secondary,
                            child: IconButton(
                              onPressed: () async {
                                final picker = ImagePicker();
                                final picked = await picker.pickImage(
                                  source: ImageSource.gallery,
                                );

                                if (picked != null) {
                                  final updated = context
                                      .read<ProfileCubit>()
                                      .state
                                      .copyWith(imagePath: picked.path);

                                  context.read<ProfileCubit>().updateProfile(
                                    updated,
                                  );
                                }
                              },
                              icon: Icon(
                                Iconsax.camera,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 20),

              CustomTextField(
                controller: nameController,
                label: "Name",
                keyType: TextInputType.text,
              ),

              const SizedBox(height: 10),

              CustomTextField(
                controller: emailController,
                label: "Email",
                keyType: TextInputType.emailAddress,
              ),

              const SizedBox(height: 10),

              CustomTextField(
                controller: phoneController,
                label: "Phone",
                keyType: TextInputType.phone,
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: CustomButtonOne(
                  text: "Save Changes",
                  onTap: () {
                    final updated = context.read<ProfileCubit>().state.copyWith(
                      name: nameController.text.trim().isEmpty
                          ? "Name"
                          : nameController.text.trim(),
                      email: emailController.text.trim().isEmpty
                          ? "youremail@gmail.com"
                          : emailController.text.trim(),
                      phone: phoneController.text.trim().isEmpty
                          ? "XXXXXXXXXX"
                          : phoneController.text.trim(),
                    );
                    context.read<ProfileCubit>().updateProfile(updated);
                    Navigator.pop(context);
                    CustomSnackbar.show(
                      context,
                      message: "Profile updated successfully",
                      type: SnackbarType.success,
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}
