import 'package:flutter/widgets.dart';

// Scroll metrics and fling velocities are both in logical pixels.
mixin _ScrollBudget on ScrollPhysics {
  @override
  bool recommendDeferredLoading(
    double velocity,
    ScrollMetrics metrics,
    BuildContext context,
  ) =>
      metrics.hasViewportDimension &&
      velocity.abs() > metrics.viewportDimension * 2.5;
}

class BouncingScrollPhysicsModified extends BouncingScrollPhysics
    with _ScrollBudget {
  const BouncingScrollPhysicsModified({
    super.parent = const RangeMaintainingScrollPhysics(),
    super.decelerationRate,
  });
  @override
  BouncingScrollPhysicsModified applyTo(ScrollPhysics? ancestor) =>
      BouncingScrollPhysicsModified(
        parent: buildParent(ancestor),
        decelerationRate: decelerationRate,
      );

  @override
  double frictionFactor(double overscrollFraction) =>
      .78 * super.frictionFactor(overscrollFraction);
  @override
  double get dragStartDistanceMotionThreshold => 3.5;
  @override
  SpringDescription get spring =>
      SpringDescription.withDampingRatio(mass: .5, stiffness: 220, ratio: 1);
}

class ClampingScrollPhysicsModified extends ClampingScrollPhysics
    with _ScrollBudget {
  const ClampingScrollPhysicsModified({
    super.parent = const RangeMaintainingScrollPhysics(),
  });
  @override
  ClampingScrollPhysicsModified applyTo(ScrollPhysics? ancestor) =>
      ClampingScrollPhysicsModified(parent: buildParent(ancestor));
}
