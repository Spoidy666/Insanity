import 'dart:async';
import '../sms_review_alerts.dart';
import '../../Theme/theme.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback? onSearch, onCloseSearch;
  final ValueNotifier<String?>? query;
  final VoidCallback onMenuTap;
  final VoidCallback? onSettingsTap;
  final bool showBackButton;
  final VoidCallback? onBackTap;
  final bool isSettingsActive;

  const CustomAppBar({
    super.key,
    required this.title,
    this.onSearch,
    this.onCloseSearch,
    this.query,
    required this.onMenuTap,
    this.onSettingsTap,
    this.showBackButton = false,
    this.onBackTap,
    this.isSettingsActive = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).scaffoldBackgroundColor;
    final ink = monochromeOn(surface);
    return AppBar(
      backgroundColor: surface,
      foregroundColor: ink,
      iconTheme: IconThemeData(color: ink),
      actionsIconTheme: IconThemeData(color: ink),
      shadowColor: Colors.transparent,
      notificationPredicate: (_) => false,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: query == null ? null : false,
      titleSpacing: query == null ? null : 0,
      title: query != null
          ? TweenAnimationBuilder<double>(
              duration: Motion.select(context),
              tween: Tween(begin: 0, end: 1),
              curve: Motion.ease,
              child: _AppSearch(query: query!),
              builder: (_, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset((1 - t) * 16, 0),
                  child: child,
                ),
              ),
            )
          : AnimatedSwitcher(
              duration: Motion.select(context),
              child: Text(title, key: ValueKey(title)),
            ),
      leading: AnimatedSwitcher(
        duration: Motion.select(context),
        child: showBackButton || query != null
            ? IconButton(
                key: const ValueKey('back'),
                tooltip: query != null ? 'Close search' : 'Back',
                icon: Icon(Iconsax.arrow_left_2, color: ink),
                onPressed: query != null ? onCloseSearch : onBackTap,
              )
            : IconButton(
                key: const ValueKey('menu'),
                icon: Icon(Icons.menu_rounded, color: ink),
                onPressed: onMenuTap,
              ),
      ),
      actions: [
        if (query == null && onSearch != null)
          IconButton(
            tooltip: 'Search transactions',
            onPressed: onSearch,
            icon: const Icon(Icons.search_rounded),
          ),
        if (!showBackButton && query == null)
          IconButton(
            onPressed: onSettingsTap ?? () {},
            tooltip: 'Settings',
            icon: SmsReviewBadge(child: Icon(Iconsax.setting_24, color: ink)),
          ),
      ],
    );
  }
}

class _AppSearch extends StatefulWidget {
  const _AppSearch({required this.query});
  final ValueNotifier<String?> query;
  @override
  State<_AppSearch> createState() => _AppSearchState();
}

class _AppSearchState extends State<_AppSearch> {
  final controller = TextEditingController();
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  void submit(String text) {
    timer?.cancel();
    if (widget.query.value != null) widget.query.value = text.trim();
  }

  @override
  Widget build(BuildContext context) {
    final ink = monochromeOn(Theme.of(context).scaffoldBackgroundColor);
    return TextField(
      autofocus: true,
      controller: controller,
      textInputAction: TextInputAction.search,
      style: TextStyle(color: ink, fontSize: 16),
      cursorColor: ink,
      onChanged: (v) {
        timer?.cancel();
        timer = Timer(const Duration(milliseconds: 260), () => submit(v));
      },
      onSubmitted: submit,
      decoration: InputDecoration(
        hintText: 'Title, note or category',
        hintStyle: TextStyle(color: ink.withValues(alpha: .55), fontSize: 15),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        suffixIcon: IconButton(
          tooltip: 'Clear search',
          icon: Icon(Icons.close_rounded, color: ink),
          onPressed: () {
            controller.clear();
            submit('');
          },
        ),
      ),
    );
  }
}
