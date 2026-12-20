import '../Bloc/Settings/customization.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/material.dart';

abstract final class Motion {
  static const ease = Curves.easeOutCubic;
  static Duration time(BuildContext context, int ms) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: (ms * context.settings.speed).round());
  static Duration press(BuildContext context) => time(context, 100);
  static Duration select(BuildContext context) => time(context, 180);
  static const tabDuration = Duration(milliseconds: 400);
  static const pageDuration = Duration(milliseconds: 240);
  static Duration page(BuildContext context) =>
      time(context, pageDuration.inMilliseconds);
  static Duration chart(BuildContext context) => time(context, 300);
  static AnimationStyle sheet(BuildContext context) => AnimationStyle(
    duration: time(context, 270),
    reverseDuration: time(context, 210),
  );
  static AnimationStyle dialog(BuildContext context) => AnimationStyle(
    duration: time(context, 200),
    reverseDuration: time(context, 150),
    curve: ease,
    reverseCurve: Curves.easeInCubic,
  );
}

class PressFeedback extends StatefulWidget {
  const PressFeedback({super.key, required this.child});
  final Widget child;
  @override
  State<PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<PressFeedback> {
  bool pressed = false;
  void update(bool value) {
    if (pressed != value) setState(() => pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return Listener(
      onPointerDown: (_) => update(true),
      onPointerUp: (_) => update(false),
      onPointerCancel: (_) => update(false),
      child: AnimatedScale(
        scale: pressed ? .96 : 1,
        duration: Motion.press(context),
        curve: Motion.ease,
        child: widget.child,
      ),
    );
  }
}

/// Mount only visited tabs. Keep covered routes alive until they are popped.
class MotionPages extends StatefulWidget {
  const MotionPages({
    super.key,
    required this.index,
    required this.tabs,
    required this.overlays,
    this.settingsPage,
  });
  final int index;
  final List<Widget> tabs;
  final Map<Object, Widget> overlays;
  final Object? settingsPage;
  Object get current => overlays.keys.lastOrNull ?? index;
  @override
  State<MotionPages> createState() => MotionPagesState();
}

class MotionPagesState extends State<MotionPages>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(_settle);
      }
    });
  final scroll = <int, ScrollController>{};
  final _viewport = GlobalKey();
  ui.Image? _backdrop;
  Curve _curve = Motion.ease;
  // Paint order follows taps, independent of the order of the tabs.
  late final layers = <Object, _Slide>{widget.current: const _Slide(0, 0)};
  final exiting = <Object, Widget>{};
  bool reduced = false;

  void scrollToTop() {
    final c = scroll[widget.index];
    if (controller.isAnimating || c == null || c.positions.length != 1) return;
    final top = c.position.minScrollExtent;
    if (reduced) {
      c.jumpTo(top);
    } else {
      c.animateTo(
        top,
        duration: Motion.tabDuration,
        curve: Curves.easeInOutQuart,
      );
    }
  }

  void _releaseFrame() {
    _backdrop?.dispose();
    _backdrop = null;
  }

  // A returning tab can't occupy its original position and slide in at
  // the same time. Retain just the composite behind the last destination.
  void _retainFrame() {
    final boundary =
        _viewport.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null ||
        !boundary.attached ||
        !boundary.hasSize ||
        boundary.size.isEmpty) {
      return;
    }
    try {
      final image = boundary.toImageSync(
        pixelRatio: math.min(2.0, MediaQuery.devicePixelRatioOf(context)),
      );
      _releaseFrame();
      _backdrop = image;
    } on StateError {
      // A surface can disappear during a resize. Keep the live pages usable.
      _releaseFrame();
    }
  }

  void _settle() {
    _releaseFrame();
    layers
      ..clear()
      ..[widget.current] = const _Slide(0, 0);
    exiting.clear();
  }

  @override
  void initState() {
    super.initState();
    scroll[widget.index] = ScrollController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && controller.isAnimating) controller.value = 1;
  }

  @override
  void didUpdateWidget(MotionPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    scroll.putIfAbsent(widget.index, ScrollController.new);
    final target = widget.current;
    if (oldWidget.current == target) return;
    if (reduced) {
      controller.stop();
      _settle();
      return;
    }

    final tabSwitch = oldWidget.overlays.isEmpty && widget.overlays.isEmpty;
    final side = widget.index > oldWidget.index ? 1.0 : -1.0;
    final t = _curve.transform(controller.value);
    // Sample the current frame before redirecting. Each page occurs at most
    // once, even on a burst such as Home -> Plan -> Wallet -> Home.
    final positions = <Object, double>{};
    for (final entry in layers.entries) {
      final x = entry.value.at(t);
      if (x.abs() >= 1) continue;
      if (x == 0) positions.clear();
      positions[entry.key] = x;
    }
    for (final entry in oldWidget.overlays.entries) {
      if (!widget.overlays.containsKey(entry.key)) {
        exiting[entry.key] = entry.value;
      }
    }
    exiting.removeWhere(
      (key, _) =>
          !positions.containsKey(key) || widget.overlays.containsKey(key),
    );
    _curve = !tabSwitch ? Curves.easeInOutCubic : Motion.ease;
    if (tabSwitch) {
      if (positions.containsKey(target)) {
        _retainFrame();
        if (_backdrop != null) {
          positions.removeWhere((id, _) => id != oldWidget.current);
        }
        positions.remove(target);
        if (_backdrop == null) {
          positions[oldWidget.current] = 0;
        }
      }
      positions[target] = side;
    } else if (!positions.containsKey(target)) {
      if (oldWidget.overlays.length > widget.overlays.length) {
        positions.removeWhere((key, _) => key is int);
        final above = Map.of(positions);
        positions
          ..clear()
          ..[target] = 0
          ..addAll(above);
      } else {
        positions[target] = 1;
      }
    }
    layers.clear();
    var aboveTarget = false;
    double distance = 0;
    for (final entry in positions.entries) {
      final end = aboveTarget ? (entry.value < 0 ? -1.0 : 1.0) : 0.0;
      layers[entry.key] = _Slide(entry.value, end);
      if (entry.key == target || aboveTarget) {
        distance = math.max(distance, (end - entry.value).abs());
      }
      if (entry.key == target) aboveTarget = true;
    }
    if (distance == 0) {
      controller.stop();
      _settle();
      return;
    }
    controller.duration =
        (tabSwitch ? Motion.tabDuration : const Duration(milliseconds: 300)) *
        distance.clamp(.25, 1.0) *
        context.settings.speed;
    controller.forward(from: 0);
  }

  @override
  void dispose() {
    _releaseFrame();
    controller.dispose();
    for (final c in scroll.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Object, Widget>{
      for (final e in scroll.entries)
        e.key: PrimaryScrollController(
          controller: e.value,
          child: widget.tabs[e.key],
        ),
      ...exiting,
      ...widget.overlays,
    };
    return RepaintBoundary(
      key: _viewport,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_backdrop != null)
              IgnorePointer(
                child: RawImage(image: _backdrop, fit: BoxFit.fill),
              ),
            for (final id in [
              ...pages.keys.where((key) => !layers.containsKey(key)),
              ...layers.keys,
            ])
              _page(id, pages[id]!),
          ],
        ),
      ),
    );
  }

  Widget _page(Object id, Widget page) {
    final active = id == widget.current;
    final slide = layers[id];
    final moving = slide != null && slide.from != slide.to;
    final animation = moving
        ? controller.drive(CurveTween(curve: _curve))
        : const AlwaysStoppedAnimation<double>(1);
    return Offstage(
      key: ValueKey(id),
      offstage: slide == null,
      child: TickerMode(
        enabled: active,
        child: ExcludeFocus(
          excluding: !active,
          child: ExcludeSemantics(
            excluding: !active,
            child: IgnorePointer(
              ignoring: !active,
              child: SlideTransition(
                position: animation.drive(
                  Tween(
                    begin: Offset((slide?.from ?? 0), 0),
                    end: Offset((slide?.to ?? 0), 0),
                  ),
                ),
                textDirection: Directionality.of(context),
                child: RepaintBoundary(child: page),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Slide {
  const _Slide(this.from, this.to);
  final double from, to;
  double at(double t) => from + (to - from) * t;
}

Future<T?> showMotionDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    animationStyle: Motion.dialog(context),
    builder: (dialogContext) {
      final animation = ModalRoute.of(dialogContext)?.animation;
      final child = builder(dialogContext);
      if (animation == null || MediaQuery.disableAnimationsOf(dialogContext)) {
        return child;
      }
      return ScaleTransition(
        scale: animation
            .drive(CurveTween(curve: Motion.ease))
            .drive(Tween(begin: .96, end: 1.0)),
        child: child,
      );
    },
  );
}
