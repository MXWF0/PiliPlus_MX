import 'package:flutter/animation.dart';

/// A bounded response for routes and clips. Start at the controller's speed,
/// accelerate briefly, then land with zero velocity and acceleration. Unlike
/// an overshooting spring this never exposes a gap beyond the page edge.
class SettleCurve extends Curve {
  const SettleCurve();

  @override
  double transformInternal(double t) {
    final remaining = 1 - t;
    return 1 - remaining * remaining * remaining * (1 + 2 * t);
  }
}
