import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';

/// Visible portions remain interactive; translation maps hits to the painted bar.
class ScrollLinkedNavigation extends StatelessWidget {
  const ScrollLinkedNavigation({
    super.key,
    required this.offset,
    required this.child,
    this.animate = true,
    this.onVisibilityChanged,
  });
  final double offset;
  final Widget child;
  final bool animate;
  final ValueChanged<double>? onVisibilityChanged;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: offset, end: offset),
    duration: animate && !MediaQuery.disableAnimationsOf(context)
        ? ScrollVisibility.duration
        : Duration.zero,
    curve: ScrollVisibility.curve,
    child: child,
    builder: (context, position, child) {
      if (onVisibilityChanged != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            onVisibilityChanged!(1 - position.clamp(0.0, 1.0));
          }
        });
      }
      return Visibility(
        visible: position < 1,
        maintainState: true,
        maintainAnimation: true,
        maintainSize: true,
        child: FractionalTranslation(
          translation: Offset(0, position),
          child: child,
        ),
      );
    },
  );
}

/// Shared hysteresis for scroll-linked controls. Positive deltas move down.
class ScrollVisibility {
  static const hideDistance = 24.0;
  static const showDistance = 48.0;
  static const duration = Duration(milliseconds: 180);
  // Continue the drag promptly, then brake gently without overshooting the
  // available height. Home, bottom navigation and floating controls share it.
  static const curve = Cubic(.22, .38, .32, 1);

  double _distance = 0;
  ScrollDirection? _accepted;
  bool _userScrolling = false;

  void reset() {
    _distance = 0;
    _accepted = null;
    _userScrolling = false;
  }

  ScrollDirection _revealAtTop() {
    _distance = -showDistance;
    return _accepted = ScrollDirection.forward;
  }

  ScrollDirection? updateDelta(
    double delta, {
    bool atTop = false,
    bool tracking = false,
  }) {
    if (atTop && delta < 0) return _revealAtTop();
    if (delta == 0) return null;
    if (_distance.sign != delta.sign) {
      _distance = 0;
      _accepted = null;
    }
    _distance += delta;
    // Once partially collapsed, let the next real drag take over immediately.
    // At either end retain the dead zone against involuntary finger movement.
    if (_distance >= (tracking ? 0 : hideDistance)) _accepted = .reverse;
    if (_distance <= (tracking ? 0 : -showDistance)) _accepted = .forward;
    return _accepted;
  }

  ScrollDirection? finish({required bool atTop}) {
    final direction = atTop ? ScrollDirection.forward : _accepted;
    reset();
    return direction;
  }

  static double settledOffset(
    double offset,
    double extent,
    ScrollDirection? direction,
  ) =>
      direction == ScrollDirection.forward ||
          (direction == null && offset < extent / 2)
      ? 0
      : extent;

  ScrollDirection? update(
    ScrollNotification notification, {
    bool tracking = false,
  }) {
    if (notification.metrics.axis != Axis.vertical) return null;
    if (notification.metrics.extentBefore == 0 &&
        (notification is OverscrollNotification &&
                notification.dragDetails != null &&
                notification.overscroll < 0 ||
            notification is ScrollUpdateNotification &&
                notification.dragDetails != null &&
                notification.scrollDelta! < 0)) {
      return _revealAtTop();
    }
    if (notification is ScrollStartNotification) {
      reset();
      _userScrolling = notification.dragDetails != null;
    } else if (notification is UserScrollNotification) {
      _userScrolling = notification.direction != .idle;
    } else if (notification is ScrollUpdateNotification &&
        (notification.dragDetails != null || _userScrolling)) {
      final metrics = notification.metrics;
      final before = metrics.pixels - notification.scrollDelta!;
      // Rubber-band motion at either edge isn't travel through the feed.
      return updateDelta(
        metrics.pixels.clamp(metrics.minScrollExtent, metrics.maxScrollExtent) -
            before.clamp(metrics.minScrollExtent, metrics.maxScrollExtent),
        tracking: tracking && notification.dragDetails != null,
      );
    } else if (notification is ScrollEndNotification) {
      return finish(atTop: notification.metrics.extentBefore == 0);
    }
    return null;
  }
}
