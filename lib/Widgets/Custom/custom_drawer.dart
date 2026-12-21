import '../sms_review_alerts.dart';
import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import '../../Theme/theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax/iconsax.dart';
import 'package:spring_autumn/Bloc/theme_state.dart';
import 'package:spring_autumn/Pages/main_page.dart';
import 'package:spring_autumn/Widgets/Custom/custom_icon_button_one.dart';
import 'package:spring_autumn/Widgets/drawer_button.dart';
import 'package:spring_autumn/Widgets/drawer_theme_toggle.dart';
import 'package:spring_autumn/Widgets/import_export/import_export.dart';
import 'package:spring_autumn/Widgets/Custom/custom_scroll_physics.dart';

class CustomDrawer extends StatelessWidget {
  final void Function(int index) onItemTap;
  final int currentIndex;
  final void Function(OverlayPage page) onOverlayNavigate;
  final OverlayPage? activeOverlay;
  const CustomDrawer({
    super.key,
    required this.onItemTap,
    required this.currentIndex,
    required this.onOverlayNavigate,
    this.activeOverlay,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Scaffold(
        body: Container(
          color: Theme.of(context).colorScheme.surface,
          child: SizedBox(
            width: 170,
            child: Padding(
              padding: const EdgeInsets.only(top: 50, left: 15),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    height: 70,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      borderRadius: BorderRadius.circular(context.panelRadius),
                      color: Theme.of(
                        context,
                      ).colorScheme.drawerTitleBackground,
                    ),
                    child: Center(
                      child: Text(
                        "Insanity",
                        style: TextStyle(
                          fontSize: AppType.section,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.tertiary,
                        ),
                      ),
                    ),
                  ),

                  const Divider(thickness: 0.3, height: 30),

                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysicsModified(),
                      child: Column(
                        children: [
                          CustomDrawerButton(
                            name: "Home",
                            onTap: () => onItemTap(0),
                            isActive:
                                activeOverlay == null && currentIndex == 0,
                            i: Iconsax.home_2,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Wallet",
                            onTap: () => onItemTap(1),
                            isActive:
                                activeOverlay == null && currentIndex == 1,
                            i: Iconsax.wallet,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Expenses",
                            onTap: () => onItemTap(2),
                            isActive:
                                activeOverlay == null && currentIndex == 2,
                            i: Iconsax.money,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Savings",
                            onTap: () => onItemTap(3),
                            isActive:
                                activeOverlay == null && currentIndex == 3,
                            i: Iconsax.wallet_money,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Recurring",
                            onTap: () => onItemTap(4),
                            isActive:
                                activeOverlay == null && currentIndex == 4,
                            i: Iconsax.graph,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Accounts",
                            onTap: () => onItemTap(5),
                            isActive:
                                activeOverlay == null && currentIndex == 5,
                            i: Icons.account_balance_outlined,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: 'Debts & Loans',
                            i: Icons.handshake_outlined,
                            onTap: () => onOverlayNavigate(OverlayPage.loans),
                            isActive: activeOverlay == OverlayPage.loans,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Graphs",
                            onTap: () {
                              onOverlayNavigate(OverlayPage.graphs);
                            },
                            isActive: activeOverlay == OverlayPage.graphs,
                            i: Icons.donut_large_rounded,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Converter",
                            onTap: () =>
                                onOverlayNavigate(OverlayPage.converter),
                            isActive: activeOverlay == OverlayPage.converter,
                            i: Icons.currency_exchange_rounded,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Import",
                            onTap: () => showImportCsvDialog(context),
                            isActive: false,
                            i: Iconsax.import_1,
                          ),
                          const SizedBox(height: 10),
                          CustomDrawerButton(
                            name: "Export",
                            onTap: () => exportTransactionsToCsv(context),
                            isActive: false,
                            i: Iconsax.export_1,
                          ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),

                  BlocBuilder<ThemeBloc, ThemeState>(
                    builder: (context, state) {
                      final isDark =
                          state.themeData.brightness == Brightness.dark;
                      return DrawerThemeToggle(
                        isDark: isDark,
                        onToggle: () =>
                            context.read<ThemeBloc>().add(ToggleTheme()),
                      );
                    },
                  ),

                  const SizedBox(height: 10),

                  SizedBox(
                    width: double.infinity,
                    child: SmsReviewBadge(
                      child: CustomIconButtonOne(
                        isActive: activeOverlay == OverlayPage.settings,
                        icon: Iconsax.setting_24,
                        onTap: () {
                          onOverlayNavigate(OverlayPage.settings);
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DrawerScaffold extends StatefulWidget {
  final Widget child;
  final ValueChanged<int> onNavigate;
  final int currentIndex;
  final void Function(OverlayPage page) onOverlayNavigate;
  final OverlayPage? activeOverlay;

  const DrawerScaffold({
    super.key,
    required this.child,
    required this.onNavigate,
    required this.currentIndex,
    required this.onOverlayNavigate,
    this.activeOverlay,
  });

  @override
  State<DrawerScaffold> createState() => DrawerScaffoldState();
}

class DrawerScaffoldState extends State<DrawerScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _targetOpen = false;
  bool _interrupted = false;

  static const double _travel = 180;
  double get _corner => context.panelRadius;
  static const double _frequency = 22;
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: _frequency * _frequency,
    damping: 2 * _frequency,
  );
  final _visible = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addListener(_syncVisibility);
  }

  void _syncVisibility() {
    _visible.value = _controller.value > 0;
  }

  void toggleDrawer() => _settle(!_targetOpen);

  void closeDrawer() {
    if (_targetOpen) _settle(false);
  }

  void _settle(bool open, [double velocity = 0]) {
    _interrupted = false;
    _targetOpen = open;
    final target = open ? 1.0 : 0.0;
    final distance = (target - _controller.value).abs();
    if (distance == 0 || MediaQuery.disableAnimationsOf(context)) {
      _controller.value = target;
      return;
    }

    // Start from the release speed. A critical spring settles without bouncing.
    // Bound its speed by the remaining travel to avoid hitting the stop early.
    final limit = _frequency * distance;
    final speed = (velocity / _travel).clamp(-limit, limit);
    _controller.animateWith(
      ScrollSpringSimulation(
        _spring,
        _controller.value,
        target,
        speed,
        tolerance: const Tolerance(distance: .0005, velocity: .02),
      ),
    );
  }

  void _onDragUpdate(DragUpdateDetails details) {
    // AnimationController clamps its value. Keep the drag itself linear.
    _controller.value += details.delta.dx / _travel;
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond.dx;
    _settle(
      velocity.abs() > 300 ? velocity > 0 : _controller.value > 0.4,
      velocity,
    );
  }

  void _onDragCancel() {
    // A vertical scroll can also cancel the horizontal recognizer.
    if (_interrupted) {
      _settle(_targetOpen);
      return;
    }
    if (!_controller.isAnimating &&
        _controller.value > 0 &&
        _controller.value < 1) {
      _settle(_controller.value > 0.4);
    }
  }

  void navigateTo(int index) {
    widget.onNavigate(index);
    _settle(false);
  }

  @override
  void dispose() {
    _controller.dispose();
    _visible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final menu = RepaintBoundary(
      child: BackdropGroup(
        child: CustomDrawer(
          onItemTap: navigateTo,
          currentIndex: widget.currentIndex,
          onOverlayNavigate: overlayNavigate,
          activeOverlay: widget.activeOverlay,
        ),
      ),
    );
    final page = RepaintBoundary(child: widget.child);

    return GestureDetector(
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragDown: (_) {
        // Catch the panel at touch-down, before the drag threshold is crossed.
        if (_controller.isAnimating) {
          _interrupted = true;
          _controller.stop();
        }
      },
      onHorizontalDragStart: (_) {
        _interrupted = false;
        _controller.stop();
      },
      onHorizontalDragCancel: _onDragCancel,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      child: Flow(
        delegate: _DrawerMotion(_controller, _travel, _corner, reduceMotion),
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: _visible,
            child: CustomPaint(
              foregroundPainter: _DrawerShade(_controller, menu: true),
              child: menu,
            ),
            builder: (context, visible, child) => ExcludeSemantics(
              excluding: !visible,
              child: TickerMode(enabled: visible, child: child!),
            ),
          ),
          ClipRRect(
            clipper: _PageCorners(_controller, _corner),
            child: ValueListenableBuilder<bool>(
              valueListenable: _visible,
              child: page,
              builder: (context, visible, child) => Stack(
                fit: StackFit.expand,
                children: [
                  ExcludeSemantics(excluding: visible, child: child!),
                  if (visible)
                    Semantics(
                      label: MaterialLocalizations.of(
                        context,
                      ).modalBarrierDismissLabel,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _settle(false),
                        child: CustomPaint(painter: _DrawerShade(_controller)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void overlayNavigate(OverlayPage page) {
    widget.onOverlayNavigate(page);
    _settle(false);
  }
}

/// Flow updates the painted positions and hit tests without rebuilding the
/// menu or page on each pointer event. Only the exposed strip needs a menu.
class _DrawerMotion extends FlowDelegate {
  _DrawerMotion(this.progress, this.travel, this.corner, this.reduceMotion)
    : super(repaint: progress);
  final Animation<double> progress;
  final double travel, corner;
  final bool reduceMotion;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) {
    return BoxConstraints.tightFor(
      width: i == 0
          ? (travel + corner).clamp(0.0, constraints.maxWidth)
          : constraints.maxWidth,
      height: constraints.maxHeight,
    );
  }

  @override
  void paintChildren(FlowPaintingContext context) {
    final t = progress.value;
    if (t > 0) {
      final shift = reduceMotion ? 0.0 : (t - 1) * travel * .5;
      context.paintChild(0, transform: Matrix4.translationValues(shift, 0, 0));
    }
    context.paintChild(
      1,
      transform: Matrix4.translationValues(travel * t, 0, 0),
    );
  }

  @override
  bool shouldRelayout(_DrawerMotion old) =>
      old.travel != travel || old.corner != corner;
  @override
  bool shouldRepaint(_DrawerMotion old) =>
      old.progress != progress ||
      old.reduceMotion != reduceMotion ||
      shouldRelayout(old);
}

class _PageCorners extends CustomClipper<RRect> {
  _PageCorners(this.progress, this.radius) : super(reclip: progress);
  final Animation<double> progress;
  final double radius;
  @override
  RRect getClip(Size size) {
    final corner = Radius.circular(radius * progress.value);
    return RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: corner,
      bottomLeft: corner,
    );
  }

  @override
  bool shouldReclip(_PageCorners old) =>
      old.progress != progress || old.radius != radius;
}

/// A flat scrim replaces the old opacity layer over the entire drawer.
class _DrawerShade extends CustomPainter {
  _DrawerShade(this.progress, {this.menu = false}) : super(repaint: progress);
  final Animation<double> progress;
  final bool menu;
  @override
  void paint(Canvas canvas, Size size) {
    final alpha = menu ? (1 - progress.value) * .35 : progress.value * .55;
    if (alpha > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.black.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool? hitTest(Offset position) => false;
  @override
  bool shouldRepaint(_DrawerShade old) =>
      old.progress != progress || old.menu != menu;
}
