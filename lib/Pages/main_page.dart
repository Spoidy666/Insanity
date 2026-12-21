import 'dart:io';
import 'loans_page.dart';
import '../Database/database_helper.dart';
import '../Database/sms_store.dart';
import '../Widgets/sms_review_alerts.dart';
import '../Settings/customization_page.dart';
import '../Settings/sms_entry_page.dart';
import '../Settings/security_page.dart';
import '../Bloc/currency/exchange_rates.dart';
import 'converter_page.dart';
import '../Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:spring_autumn/Pages/about_page.dart';
import 'package:spring_autumn/Pages/home_page.dart';
import 'package:spring_autumn/Pages/payments_page.dart';
import 'package:spring_autumn/Pages/recurring_page.dart';
import 'package:spring_autumn/Pages/savings_page.dart';
import 'package:spring_autumn/Pages/visual_representation_page.dart';
import 'package:spring_autumn/Pages/wallet_page.dart';
import 'package:spring_autumn/Settings/glass_settings.dart';
import 'package:spring_autumn/Settings/settings_page.dart';
import 'package:spring_autumn/Theme/glass.dart';
import 'package:spring_autumn/Widgets/Custom/custom_app_bar.dart';
import 'package:spring_autumn/Widgets/Custom/custom_bottom_navbar.dart';
import 'package:spring_autumn/Widgets/Custom/custom_drawer.dart';
import 'package:spring_autumn/Widgets/Custom/custom_floating_action_button.dart';
import 'package:spring_autumn/Widgets/Custom/custom_floating_navbar.dart';
import 'package:spring_autumn/Widgets/Glass/custom_glass_floating_action_button.dart';
import 'package:spring_autumn/Widgets/Transaction/add_transaction_sheet.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'dart:math';

enum OverlayPage {
  loans,
  security,
  converter,
  sms,
  goal,
  account,
  archived,
  notifications,
  settings,
  graphs,
  glass,
  about,
  customization,
  tiles,
  dashboard,
  grouping,
  gestures,
  charts,
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});
  static void openAgreement(BuildContext context, String id) {
    final host = context.findAncestorStateOfType<_MainPageState>();
    if (host != null) {
      host._pushOverlay(OverlayPage.loans, agreement: id);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Debts & Loans')),
            body: LoansPage(agreement: id),
          ),
        ),
      );
    }
  }

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  final _rates = ExchangeRates();
  int _reviewRequest = 0;

  void _reviewSms() {
    _drawerKey.currentState?.closeDrawer();
    if (_currentOverlay == OverlayPage.sms) {
      setState(() => _reviewRequest++);
    } else {
      _reviewRequest++;
      _pushOverlay(OverlayPage.sms);
    }
  }

  final List<OverlayPage> _pageStack = [];
  bool get _hasOverlay => _pageStack.isNotEmpty;
  OverlayPage? get _currentOverlay => _pageStack.lastOrNull;

  String? _agreement;
  void _pushOverlay(OverlayPage page, {String? agreement}) {
    _search(false);
    if (_currentOverlay == page) return;
    if (_currentOverlay == OverlayPage.converter) _rates.leave();
    setState(() {
      if (page == OverlayPage.loans) _agreement = agreement;
      _pageStack.remove(page);
      _pageStack.add(page);
    });
  }

  void _popOverlay() {
    if (_currentOverlay == OverlayPage.converter) _rates.leave();
    if (_pageStack.isNotEmpty) setState(() => _pageStack.removeLast());
  }

  Widget? _goal, _account, _archived;
  Widget _buildOverlayWidget(OverlayPage page) {
    return switch (page) {
      OverlayPage.loans => LoansPage(
        key: ValueKey(_agreement),
        agreement: _agreement,
      ),
      OverlayPage.security => SecurityPage(rates: _rates),
      OverlayPage.converter => ConverterPage(
        rates: _rates,
        openSecurity: () => _pushOverlay(OverlayPage.security),
      ),
      OverlayPage.sms => SmsEntryPage(key: ValueKey(_reviewRequest)),
      OverlayPage.goal => _goal!,
      OverlayPage.account => _account!,
      OverlayPage.archived => _archived!,
      OverlayPage.notifications => const NotificationSettings(),
      OverlayPage.settings => SettingsPage(onOverlayNavigate: _pushOverlay),
      OverlayPage.graphs => const VisualRepresentationPage(),
      OverlayPage.customization => CustomizationPage(navigate: _pushOverlay),
      OverlayPage.tiles => const SectionPage(section: Section.tiles),
      OverlayPage.dashboard => const SectionPage(section: Section.home),
      OverlayPage.grouping => const SectionPage(section: Section.groups),
      OverlayPage.charts => const SectionPage(section: Section.charts),
      OverlayPage.gestures => const SectionPage(section: Section.gestures),
      OverlayPage.glass => const GlassSettingsPage(),

      OverlayPage.about => AboutPage(
        openSecurity: () => _pushOverlay(OverlayPage.security),
        openSms: () => _pushOverlay(OverlayPage.sms),
      ),
    };
  }

  final GlobalKey<DrawerScaffoldState> _drawerKey =
      GlobalKey<DrawerScaffoldState>();

  final _pagesKey = GlobalKey<MotionPagesState>();
  int _currentIndex = 0;

  final _queries = List.generate(3, (_) => ValueNotifier<String?>(null));
  bool _searching = false;
  void _search(bool open) {
    if (!_searching && !open) return;
    _queries[_currentIndex].value = open ? '' : null;
    setState(() => _searching = open);
  }

  @override
  void dispose() {
    _rates.dispose();
    for (final q in _queries) {
      q.dispose();
    }
    super.dispose();
  }

  late final List<Widget> _pages = [
    for (int i = 0; i < 3; i++)
      ValueListenableBuilder<String?>(
        valueListenable: _queries[i],
        builder: (context, query, _) => switch (i) {
          0 => HomePage(query: query),
          1 => WalletPage(query: query),
          _ => PaymentsPage(query: query),
        },
      ),
    const SavingsPage(),
    const RecurringPage(),
    // Paint the tab background even while the account data is loading.
    const Scaffold(body: AccountsPage()),
  ];

  void _onBottomTap(int index) {
    if (!_hasOverlay && index == _currentIndex) {
      _pagesKey.currentState?.scrollToTop();
      return;
    }
    _onTabChange(index);
  }

  void _onTabChange(int newIndex) {
    if (_currentOverlay == OverlayPage.converter) _rates.leave();
    _search(false);
    if (!_hasOverlay && newIndex == _currentIndex) return;
    setState(() {
      _pageStack.clear();
      _currentIndex = newIndex;
    });
  }

  @override
  Widget build(BuildContext context) {
    final homeSearch = context
        .watchSection(Section.home)
        .enabled(Option.search);
    final page = PopScope(
      canPop: !_hasOverlay && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searching) _search(false);
        if (!didPop && _hasOverlay) _popOverlay();
      },
      child: DrawerScaffold(
        currentIndex: _currentIndex,
        onNavigate: _onTabChange,
        onOverlayNavigate: _pushOverlay,
        activeOverlay: _currentOverlay,
        key: _drawerKey,
        child: SafeArea(
          top: false,
          child: Scaffold(
            appBar: CustomAppBar(
              title:
                  _currentOverlay?.label ??
                  switch (_currentIndex) {
                    1 => 'Wallet',
                    3 => 'Savings',
                    4 => 'Recurring',
                    5 => 'Accounts',
                    2 => 'Expenses',
                    _ => '',
                  },
              onSearch:
                  !_hasOverlay &&
                      _currentIndex < 3 &&
                      (_currentIndex != 0 || homeSearch)
                  ? () => _search(true)
                  : null,
              onCloseSearch: _searching ? () => _search(false) : null,
              query: _searching ? _queries[_currentIndex] : null,
              showBackButton: _hasOverlay,
              onBackTap: _popOverlay,
              onMenuTap: () => _drawerKey.currentState?.toggleDrawer(),
              onSettingsTap: () => _pushOverlay(OverlayPage.settings),
              isSettingsActive: _currentOverlay == OverlayPage.settings,
            ),
            body: ValueListenableBuilder<GlassConfig>(
              valueListenable: glassConfig,
              builder: (context, config, _) {
                final fab = _hasOverlay || _searching
                    ? null
                    : _buildFAB(config);
                final controls = Stack(
                  children: [
                    if (config.navbar)
                      FloatingGlassNavBar(
                        currentIndex: _hasOverlay ? -1 : _currentIndex,
                        onTap: _onBottomTap,
                      ),
                    if (fab != null)
                      Positioned(
                        bottom: config.navbar ? 85 : 20,
                        right: 20,
                        child: fab,
                      ),
                  ],
                );
                return Stack(
                  children: [
                    SavingsNavigation(
                      close: _popOverlay,
                      open: (page, route) {
                        switch (route) {
                          case SavingsRoute.accounts:
                            _onTabChange(5);
                            return;
                          case SavingsRoute.account:
                            _account = page;
                            _pushOverlay(OverlayPage.account);
                          case SavingsRoute.goal:
                            _goal = page;
                            _pushOverlay(OverlayPage.goal);
                          case SavingsRoute.archived:
                            _archived = page;
                            _pushOverlay(OverlayPage.archived);
                        }
                      },
                      child: MotionPages(
                        key: _pagesKey,
                        settingsPage: OverlayPage.settings,
                        index: _currentIndex,
                        tabs: _pages,
                        overlays: {
                          for (final page in _pageStack)
                            page: ColoredBox(
                              color: Theme.of(context).colorScheme.surface,
                              child: _buildOverlayWidget(page),
                            ),
                        },
                      ),
                    ),
                    if (config.navbar || (config.fab && fab != null))
                      LiquidGlassLayer(
                        settings: LiquidGlassSettings(
                          thickness: 25,
                          lightAngle: pi / 2,
                          chromaticAberration: .15,
                        ),
                        child: controls,
                      )
                    else if (fab != null)
                      controls,
                  ],
                );
              },
            ),
            bottomNavigationBar: ValueListenableBuilder<GlassConfig>(
              valueListenable: glassConfig,
              builder: (context, config, _) {
                return config.navbar
                    ? const SizedBox.shrink()
                    : CustomBottomNavBar(
                        currentIndex: _hasOverlay ? -1 : _currentIndex,
                        onTap: _onBottomTap,
                      );
              },
            ),
          ),
        ),
      ),
    );
    if (!Platform.isAndroid) return page;
    return SmsReviewAlerts(
      pending: () => SmsStore(ledgerDatabase).pendingIds(),
      onReview: _reviewSms,
      child: page,
    );
  }

  Widget? _buildFAB(GlassConfig config) {
    void openSheet({Type? type}) {
      showModalBottomSheet(
        context: context,
        sheetAnimationStyle: Motion.sheet(context),
        isScrollControlled: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.settings.number(Option.corners)),
          ),
        ),
        builder: (_) => type == null
            ? const AddTransactionSheet()
            : AddTransactionSheet(defaultType: type),
      );
    }

    Widget buildButton(IconData icon, VoidCallback onTap) {
      return config.fab
          ? GlassFloatingActionButton(icon: icon, onTap: onTap)
          : CustomFloatingActionButton(icon: icon, onTap: onTap);
    }

    switch (_currentIndex) {
      case 0:
        return buildButton(Iconsax.card_add, () => openSheet());
      case 1:
        return buildButton(
          Iconsax.card_send,
          () => openSheet(type: Type.income),
        );
      case 2:
        return buildButton(Iconsax.card_receive, () => openSheet());
      case 4:
        return buildButton(Iconsax.add_circle, () => showSchedule(context));
      case 3:
        return buildButton(
          Iconsax.add_circle,
          () => showAddSavingSheet(context),
        );
      default:
        return null;
    }
  }
}

extension OverlayPageLabel on OverlayPage {
  String get label => switch (this) {
    OverlayPage.converter => "Currency converter",
    OverlayPage.loans => "Debts & Loans",
    OverlayPage.security => "Security",
    OverlayPage.goal => 'Savings details',
    OverlayPage.account => 'Account activity',
    OverlayPage.archived => 'Archived savings',
    OverlayPage.notifications => "Reminders",
    OverlayPage.sms => "SMS Entry",
    OverlayPage.settings => "Settings",
    OverlayPage.customization => 'Customization',
    OverlayPage.tiles => 'Transaction tiles',
    OverlayPage.dashboard => 'Home screen',
    OverlayPage.grouping => 'Grouping',
    OverlayPage.gestures => 'Gestures',
    OverlayPage.charts => 'Charts',
    OverlayPage.graphs => "Graph View",
    OverlayPage.glass => "Glass Theme",
    OverlayPage.about => "About",
  };
}
