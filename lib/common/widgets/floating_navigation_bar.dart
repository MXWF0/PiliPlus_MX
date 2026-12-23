// Copyright 2014 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:material_ui/material_ui.dart';

const double _kMaxLabelTextScaleFactor = 1.3;

const _kNavigationHeight = 64.0;
const _kIndicatorHeight = _kNavigationHeight - 2 * _kIndicatorPaddingInt;
const _kIndicatorWidth = 86.0;
const _kIndicatorPaddingInt = 4.0;
const _kIndicatorPadding = EdgeInsets.all(_kIndicatorPaddingInt);
const _kBorderRadius = BorderRadius.all(.circular(_kNavigationHeight / 2));
const _kNavigationShape = RoundedSuperellipseBorder(
  borderRadius: _kBorderRadius,
);

/// ref [NavigationBar]
class FloatingNavigationBar extends StatefulWidget {
  static const surfaceShape = _kNavigationShape;

  const FloatingNavigationBar({
    super.key,
    this.animationDuration = const Duration(milliseconds: 280),
    this.selectedIndex = 0,
    required this.destinations,
    this.onDestinationSelected,
    this.backgroundColor,
    this.elevation,
    this.shadowColor,
    this.surfaceTintColor,
    this.indicatorColor,
    this.indicatorShape,
    this.labelBehavior,
    this.overlayColor,
    this.labelTextStyle,
    this.labelPadding,
    this.bottomPadding = 8.0,
    this.height = _kNavigationHeight,
    this.itemWidth = _kIndicatorWidth,
  }) : assert(destinations.length >= 2),
       assert(0 <= selectedIndex && selectedIndex < destinations.length);

  final Duration animationDuration;
  final int selectedIndex;
  final List<Widget> destinations;
  final ValueChanged<int>? onDestinationSelected;
  final Color? backgroundColor;
  final double? elevation;
  final Color? shadowColor;
  final Color? surfaceTintColor;
  final Color? indicatorColor;
  final ShapeBorder? indicatorShape;
  final NavigationDestinationLabelBehavior? labelBehavior;
  final WidgetStateProperty<Color?>? overlayColor;
  final WidgetStateProperty<TextStyle?>? labelTextStyle;
  final EdgeInsetsGeometry? labelPadding;
  final double bottomPadding;
  final double height;
  final double itemWidth;

  @override
  State<FloatingNavigationBar> createState() => _FloatingNavigationBarState();
}

class _FloatingNavigationBarState extends State<FloatingNavigationBar> {
  final _tapCallbacks = <int, VoidCallback>{};

  VoidCallback _handleTap(int index) => _tapCallbacks.putIfAbsent(
    index,
    () =>
        () => widget.onDestinationSelected?.call(index),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final glass = AdvancedMaterials.isEnabled(context);
    final defaults = _NavigationBarDefaultsM3(context, glass: glass);

    final navigationBarTheme = NavigationBarTheme.of(context);
    final effectiveLabelBehavior =
        widget.labelBehavior ??
        navigationBarTheme.labelBehavior ??
        defaults.labelBehavior!;

    final padding = MediaQuery.viewPaddingOf(context);
    final barElevation =
        widget.elevation ??
        navigationBarTheme.elevation ??
        (glass ? 10.0 : 0.0);

    return LayoutBuilder(
      builder: (context, available) => Padding(
        padding: .fromLTRB(
          padding.left,
          0,
          padding.right,
          widget.bottomPadding + padding.bottom,
        ),
        child: SizedBox(
          height: widget.height,
          width: math.min(
            widget.destinations.length * widget.itemWidth,
            math.max(0, available.maxWidth - padding.horizontal),
          ),
          child: SurfaceMaterial(
            kind: SurfaceMaterialKind.navigationBar,
            material: Material(
              color: ElevationOverlay.applySurfaceTint(
                widget.backgroundColor ??
                    navigationBarTheme.backgroundColor ??
                    defaults.backgroundColor!,
                widget.surfaceTintColor ??
                    navigationBarTheme.surfaceTintColor ??
                    defaults.surfaceTintColor,
                widget.elevation ??
                    navigationBarTheme.elevation ??
                    (glass ? 10.0 : defaults.elevation!),
              ),
              elevation: barElevation,
              shadowColor:
                  widget.shadowColor ??
                  navigationBarTheme.shadowColor ??
                  (glass
                      ? colors.shadow.withValues(
                          alpha: colors.isDark ? .48 : .20,
                        )
                      : defaults.shadowColor),
              shape: RoundedSuperellipseBorder(
                side: glass ? BorderSide.none : defaults.borderSide,
                borderRadius: .circular(widget.height / 2),
              ),
              child: Padding(
                padding: _kIndicatorPadding,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final count = widget.destinations.length;
                    final direction = Directionality.of(context);
                    final reduceMotion = MediaQuery.disableAnimationsOf(
                      context,
                    );
                    final itemWidth = constraints.maxWidth / count;
                    final physicalIndex = direction == TextDirection.ltr
                        ? widget.selectedIndex
                        : count - 1 - widget.selectedIndex;
                    final indicatorWidth = math.min(
                      itemWidth,
                      widget.itemWidth,
                    );
                    final target =
                        physicalIndex * itemWidth +
                        (itemWidth - indicatorWidth) / 2;
                    return _ElasticNavigationIndicator(
                      // Layout changes snap to the new geometry.
                      key: ValueKey((
                        constraints.biggest,
                        count,
                        direction,
                        reduceMotion,
                      )),
                      target: Rect.fromLTWH(
                        target,
                        0,
                        indicatorWidth,
                        constraints.maxHeight,
                      ),
                      duration: reduceMotion
                          ? Duration.zero
                          : widget.animationDuration,
                      color:
                          widget.indicatorColor ??
                          navigationBarTheme.indicatorColor ??
                          defaults.indicatorColor!,
                      borderSide: defaults.indicatorBorderSide,
                      shadows: defaults.indicatorShadows,
                      itemWidth: itemWidth,
                      selectedIndex: widget.selectedIndex,
                      destinations: widget.destinations,
                      onSelected: widget.onDestinationSelected,
                      child: Row(
                        crossAxisAlignment: .stretch,
                        children: <Widget>[
                          for (int i = 0; i < count; i++)
                            Expanded(
                              child: _NavigationDestinationInfo(
                                index: i,
                                totalNumberOfDestinations:
                                    widget.destinations.length,
                                selectedAnimation: i == widget.selectedIndex
                                    ? kAlwaysCompleteAnimation
                                    : kAlwaysDismissedAnimation,
                                labelBehavior: effectiveLabelBehavior,
                                indicatorColor: widget.indicatorColor,
                                indicatorShape: widget.indicatorShape,
                                overlayColor: widget.overlayColor,
                                onTap: _handleTap(i),
                                labelTextStyle: widget.labelTextStyle,
                                labelPadding: widget.labelPadding,
                                child: widget.destinations[i],
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ElasticNavigationIndicator extends StatefulWidget {
  const _ElasticNavigationIndicator({
    super.key,
    required this.target,
    required this.duration,
    required this.color,
    required this.itemWidth,
    required this.selectedIndex,
    required this.destinations,
    required this.onSelected,
    required this.child,
    this.borderSide = BorderSide.none,
    this.shadows,
  });

  final Rect target;
  final double itemWidth;
  final int selectedIndex;
  final List<Widget> destinations;
  final ValueChanged<int>? onSelected;
  final Widget child;
  final Duration duration;
  final Color color;
  final BorderSide borderSide;
  final List<BoxShadow>? shadows;

  @override
  State<_ElasticNavigationIndicator> createState() =>
      _ElasticNavigationIndicatorState();
}

class _ElasticNavigationIndicatorState
    extends State<_ElasticNavigationIndicator>
    with SingleTickerProviderStateMixin {
  static const _lead = Interval(0, .64, curve: Cubic(.28, .06, .30, 1));
  static const _recoil = Interval(.64, 1, curve: Curves.easeInOutSine);
  static const _trail = Interval(.14, 1, curve: Cubic(.30, .02, .29, 1));

  late final _animation = AnimationController(vsync: this, value: 1);
  late Rect _from = widget.target;
  late Rect _to = widget.target;
  Offset? _drag;

  int? _destination(Offset position) {
    final count = widget.destinations.length;
    if (position.dx < 0 ||
        position.dx >= count * widget.itemWidth ||
        position.dy < -20 ||
        position.dy > widget.target.height + 20) {
      return null;
    }
    final physical = (position.dx / widget.itemWidth).floor();
    final index = Directionality.of(context) == TextDirection.ltr
        ? physical
        : count - 1 - physical;
    final destination = widget.destinations[index];
    if (destination is FloatingNavigationDestination && !destination.enabled) {
      return null;
    }
    return index;
  }

  void _track(Offset position) {
    final half = widget.itemWidth / 2;
    final center = position.dx.clamp(
      half,
      widget.destinations.length * widget.itemWidth - half,
    );
    // Inflate under the finger. Keep the centre locked to the pointer and
    // leave the label layout and destination hit boxes alone.
    final stretch = widget.duration == Duration.zero
        ? 0.0
        : math.min(2.5, widget.target.width * .04);
    _to = Rect.fromCenter(
      center: Offset(center, widget.target.center.dy),
      width: widget.target.width + 2 * stretch,
      height: widget.target.height + stretch,
    );
    _drag = position;
  }

  void _start(DragStartDetails details) {
    _from = _visible;
    _track(details.localPosition);
    // Pick up from the painted capsule, even in the middle of a tap flight.
    // Update its destination without restarting the clock on each move.
    if (widget.duration == Duration.zero) {
      _animation.value = 1;
    } else {
      _animation.duration = const Duration(milliseconds: 96);
      _animation.forward(from: 0);
    }
  }

  void _finish({bool cancel = false}) {
    final position = _drag;
    if (position == null) return;
    final index = cancel ? null : _destination(position);
    _from = _visible;
    _drag = null;
    // The page owns selection. A rejected change or cancellation settles back.
    _settle();
    if (index != null && index != widget.selectedIndex) {
      widget.onSelected?.call(index);
    }
  }

  Rect get _visible {
    final t = _animation.value;
    if (t == 1) return _to;
    if (t == 0) return _from;
    if (_drag != null) {
      return Rect.lerp(_from, _to, Curves.easeOutCubic.transform(t))!;
    }

    final distance = _to.center.dx - _from.center.dx;
    final movingRight = distance >= 0;
    final leadStart = movingRight ? _from.right : _from.left;
    final leadEnd = movingRight ? _to.right : _to.left;
    final overshoot = (distance * .05).clamp(-3.0, 3.0);
    final leading =
        lerpDouble(leadStart, leadEnd + overshoot, _lead.transform(t))! -
        overshoot * _recoil.transform(t);
    final trailing = lerpDouble(
      movingRight ? _from.left : _from.right,
      movingRight ? _to.left : _to.right,
      _trail.transform(t),
    )!;
    // Keep multi-tab jumps readable, and keep the edges ordered on reversals.
    final width = ((leading - trailing) * (movingRight ? 1 : -1)).clamp(
      _to.width,
      _to.width * 1.4,
    );
    return Rect.fromLTWH(
      movingRight ? leading - width : leading,
      lerpDouble(_from.top, _to.top, _lead.transform(t))!,
      width,
      lerpDouble(_from.height, _to.height, _lead.transform(t))!,
    );
  }

  @override
  void didUpdateWidget(_ElasticNavigationIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.target == oldWidget.target) return;
    _from = _visible;
    _drag = null;
    _settle();
  }

  void _settle() {
    _to = widget.target;
    if (widget.duration == Duration.zero || _from == _to) {
      _animation.value = 1;
    } else {
      final distance = (_from.center.dx - _to.center.dx).abs();
      _animation.duration =
          widget.duration *
          (.64 + .36 * (distance / widget.itemWidth).clamp(0, 1));
      _animation.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onSelected != null && widget.itemWidth > 0;
    return Listener(
      // An accepted Flutter drag may otherwise report an end on pointer loss.
      onPointerCancel: (_) => _finish(cancel: true),
      child: GestureDetector(
        excludeFromSemantics: true,
        onHorizontalDragStart: interactive ? _start : null,
        onHorizontalDragUpdate: interactive
            ? (details) {
                if (_drag != null) {
                  setState(() => _track(details.localPosition));
                }
              }
            : null,
        onHorizontalDragEnd: interactive ? (_) => _finish() : null,
        onHorizontalDragCancel: interactive
            ? () => _finish(cancel: true)
            : null,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: IgnorePointer(child: _indicator())),
            widget.child,
          ],
        ),
      ),
    );
  }

  Widget _indicator() => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) {
      final rect = _visible;
      return Align(
        alignment: Alignment.centerLeft,
        child: Transform.translate(
          offset: Offset(rect.left, 0),
          child: Transform.scale(
            scaleY: rect.height / widget.target.height,
            child: NavigationIndicator(
              color: widget.color,
              width: rect.width,
              height: widget.target.height,
              borderSide: widget.borderSide,
              shadows: widget.shadows,
            ),
          ),
        ),
      );
    },
  );
}

class FloatingNavigationDestination extends StatelessWidget {
  const FloatingNavigationDestination({
    super.key,
    required this.icon,
    this.selectedIcon,
    required this.label,
    this.tooltip,
    this.enabled = true,
  });

  final Widget icon;

  final Widget? selectedIcon;

  final String label;

  final String? tooltip;

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final info = _NavigationDestinationInfo.of(context);
    const selectedState = <WidgetState>{WidgetState.selected};
    const unselectedState = <WidgetState>{};
    const disabledState = <WidgetState>{WidgetState.disabled};

    final colors = Theme.of(context).colorScheme;
    final glass = AdvancedMaterials.isEnabled(context);
    final navigationBarTheme = NavigationBarTheme.of(context);
    final defaults = _NavigationBarDefaultsM3(context, glass: glass);
    final animation = info.selectedAnimation;

    return Stack(
      alignment: .center,
      clipBehavior: .none,
      children: [
        _NavigationDestinationBuilder(
          label: label,
          tooltip: tooltip,
          enabled: enabled,
          buildIcon: (context) {
            final IconThemeData selectedIconTheme =
                navigationBarTheme.iconTheme?.resolve(selectedState) ??
                defaults.iconTheme!.resolve(selectedState)!;
            final baseUnselectedIconTheme =
                navigationBarTheme.iconTheme?.resolve(unselectedState) ??
                defaults.iconTheme!.resolve(unselectedState)!;
            final IconThemeData unselectedIconTheme =
                glass &&
                    baseUnselectedIconTheme.color == colors.onSurfaceVariant
                ? baseUnselectedIconTheme.copyWith(
                    color: Color.lerp(
                      colors.onSurfaceVariant,
                      colors.onSurface,
                      .38,
                    ),
                  )
                : baseUnselectedIconTheme;
            final IconThemeData disabledIconTheme =
                navigationBarTheme.iconTheme?.resolve(disabledState) ??
                defaults.iconTheme!.resolve(disabledState)!;

            final Widget selectedIconWidget = IconTheme.merge(
              data: enabled ? selectedIconTheme : disabledIconTheme,
              child: selectedIcon ?? icon,
            );
            final Widget unselectedIconWidget = IconTheme.merge(
              data: enabled ? unselectedIconTheme : disabledIconTheme,
              child: icon,
            );
            return _StatusTransitionWidgetBuilder(
              animation: animation,
              builder: (context, child) {
                return animation.isForwardOrCompleted
                    ? selectedIconWidget
                    : unselectedIconWidget;
              },
            );
          },
          buildLabel: (context) {
            final TextStyle? effectiveSelectedLabelTextStyle =
                info.labelTextStyle?.resolve(selectedState) ??
                navigationBarTheme.labelTextStyle?.resolve(selectedState) ??
                defaults.labelTextStyle!.resolve(selectedState);
            final TextStyle? effectiveUnselectedLabelTextStyle =
                info.labelTextStyle?.resolve(unselectedState) ??
                navigationBarTheme.labelTextStyle?.resolve(unselectedState) ??
                defaults.labelTextStyle!.resolve(unselectedState);
            final TextStyle? effectiveDisabledLabelTextStyle =
                info.labelTextStyle?.resolve(disabledState) ??
                navigationBarTheme.labelTextStyle?.resolve(disabledState) ??
                defaults.labelTextStyle!.resolve(disabledState);
            final EdgeInsetsGeometry labelPadding =
                info.labelPadding ??
                navigationBarTheme.labelPadding ??
                defaults.labelPadding!;

            final textStyle = enabled
                ? animation.isForwardOrCompleted
                      ? effectiveSelectedLabelTextStyle
                      : effectiveUnselectedLabelTextStyle
                : effectiveDisabledLabelTextStyle;

            return Padding(
              padding: labelPadding,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: _kMaxLabelTextScaleFactor,
                child: Text(
                  label,
                  style: textStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _NavigationDestinationBuilder extends StatefulWidget {
  const _NavigationDestinationBuilder({
    required this.buildIcon,
    required this.buildLabel,
    required this.label,
    this.tooltip,
    this.enabled = true,
  });

  final WidgetBuilder buildIcon;

  final WidgetBuilder buildLabel;

  final String label;

  final String? tooltip;

  final bool enabled;

  @override
  State<_NavigationDestinationBuilder> createState() =>
      _NavigationDestinationBuilderState();
}

class _NavigationDestinationBuilderState
    extends State<_NavigationDestinationBuilder> {
  final GlobalKey iconKey = GlobalKey();
  int? _pointer;

  void _release(PointerEvent event) {
    if (event.pointer == _pointer) setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final info = _NavigationDestinationInfo.of(context);

    final animate = widget.enabled && !MediaQuery.disableAnimationsOf(context);
    final child = Listener(
      onPointerDown: animate
          ? (event) => setState(() => _pointer = event.pointer)
          : null,
      onPointerUp: _release,
      onPointerCancel: _release,
      onPointerMove: (event) {
        if (_pointer == event.pointer &&
            !(Offset.zero & context.size!).contains(event.localPosition)) {
          _release(event);
        }
      },
      child: GestureDetector(
        behavior: .opaque,
        onTap: widget.enabled ? info.onTap : null,
        child: AnimatedScale(
          scale: animate && _pointer != null ? .91 : 1,
          duration: !animate
              ? Duration.zero
              : Duration(milliseconds: _pointer == null ? 210 : 82),
          curve: _pointer == null ? Curves.easeOutBack : Curves.easeOutCubic,
          child: _NavigationBarDestinationLayout(
            icon: widget.buildIcon(context),
            iconKey: iconKey,
            label: widget.buildLabel(context),
          ),
        ),
      ),
    );
    if (info.labelBehavior == .alwaysShow) {
      return child;
    }
    return _NavigationBarDestinationTooltip(
      message: widget.tooltip ?? widget.label,
      child: child,
    );
  }
}

class _NavigationDestinationInfo extends InheritedWidget {
  const _NavigationDestinationInfo({
    required this.index,
    required this.totalNumberOfDestinations,
    required this.selectedAnimation,
    required this.labelBehavior,
    required this.indicatorColor,
    required this.indicatorShape,
    required this.overlayColor,
    required this.onTap,
    this.labelTextStyle,
    this.labelPadding,
    required super.child,
  });

  final int index;

  final int totalNumberOfDestinations;

  final Animation<double> selectedAnimation;

  final NavigationDestinationLabelBehavior labelBehavior;

  final Color? indicatorColor;

  final ShapeBorder? indicatorShape;

  final WidgetStateProperty<Color?>? overlayColor;

  final VoidCallback onTap;

  final WidgetStateProperty<TextStyle?>? labelTextStyle;

  final EdgeInsetsGeometry? labelPadding;

  static _NavigationDestinationInfo of(BuildContext context) {
    final _NavigationDestinationInfo? result = context
        .dependOnInheritedWidgetOfExactType<_NavigationDestinationInfo>();
    assert(
      result != null,
      'Navigation destinations need a _NavigationDestinationInfo parent, '
      'which is usually provided by NavigationBar.',
    );
    return result!;
  }

  @override
  bool updateShouldNotify(_NavigationDestinationInfo oldWidget) {
    return index != oldWidget.index ||
        totalNumberOfDestinations != oldWidget.totalNumberOfDestinations ||
        selectedAnimation != oldWidget.selectedAnimation ||
        labelBehavior != oldWidget.labelBehavior ||
        labelTextStyle != oldWidget.labelTextStyle ||
        labelPadding != oldWidget.labelPadding ||
        onTap != oldWidget.onTap;
  }
}

class NavigationIndicator extends StatelessWidget {
  const NavigationIndicator({
    super.key,
    this.color,
    this.width = _kIndicatorWidth,
    this.height = _kIndicatorHeight,
    this.borderSide = BorderSide.none,
    this.shadows,
  });

  final Color? color;
  final double width;
  final double height;
  final BorderSide borderSide;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: RoundedSuperellipseBorder(
        borderRadius: .circular(height / 2),
        side: borderSide,
      ),
      color: color ?? Theme.of(context).colorScheme.secondary,
      shadows: shadows,
    ),
    child: SizedBox(width: width, height: height),
  );
}

class _NavigationBarDestinationLayout extends StatelessWidget {
  const _NavigationBarDestinationLayout({
    required this.icon,
    required this.iconKey,
    required this.label,
  });

  final Widget icon;

  final GlobalKey iconKey;

  final Widget label;

  @override
  Widget build(BuildContext context) {
    return _DestinationLayoutAnimationBuilder(
      builder: (context, animation) {
        return CustomMultiChildLayout(
          delegate: _NavigationDestinationLayoutDelegate(animation: animation),
          children: <Widget>[
            LayoutId(
              id: _NavigationDestinationLayoutDelegate.iconId,
              child: KeyedSubtree(key: iconKey, child: icon),
            ),
            LayoutId(
              id: _NavigationDestinationLayoutDelegate.labelId,
              child: FadeTransition(
                alwaysIncludeSemantics: true,
                opacity: animation,
                child: label,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DestinationLayoutAnimationBuilder extends StatelessWidget {
  const _DestinationLayoutAnimationBuilder({required this.builder});

  final Widget Function(BuildContext, Animation<double>) builder;

  @override
  Widget build(BuildContext context) {
    final info = _NavigationDestinationInfo.of(context);
    switch (info.labelBehavior) {
      case NavigationDestinationLabelBehavior.alwaysShow:
        return builder(context, kAlwaysCompleteAnimation);
      case NavigationDestinationLabelBehavior.alwaysHide:
        return builder(context, kAlwaysDismissedAnimation);
      case NavigationDestinationLabelBehavior.onlyShowSelected:
        return _CurvedAnimationBuilder(
          animation: info.selectedAnimation,
          curve: Curves.easeInOutCubicEmphasized,
          reverseCurve: Curves.easeInOutCubicEmphasized.flipped,
          builder: builder,
        );
    }
  }
}

class _NavigationBarDestinationTooltip extends StatelessWidget {
  const _NavigationBarDestinationTooltip({
    required this.message,
    required this.child,
  });

  final String message;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: message,
      verticalOffset: 34,
      excludeFromSemantics: true,
      preferBelow: false,
      child: child,
    );
  }
}

class _NavigationDestinationLayoutDelegate extends MultiChildLayoutDelegate {
  _NavigationDestinationLayoutDelegate({required this.animation})
    : super(relayout: animation);

  final Animation<double> animation;

  static const int iconId = 1;

  static const int labelId = 2;

  @override
  void performLayout(Size size) {
    double halfWidth(Size size) => size.width / 2;
    double halfHeight(Size size) => size.height / 2;

    final Size iconSize = layoutChild(iconId, BoxConstraints.loose(size));
    final Size labelSize = layoutChild(labelId, BoxConstraints.loose(size));

    final double yPositionOffset = Tween<double>(
      begin: halfHeight(iconSize),

      end: halfHeight(iconSize) + halfHeight(labelSize),
    ).transform(animation.value);
    final double iconYPosition = halfHeight(size) - yPositionOffset;

    positionChild(
      iconId,
      Offset(
        halfWidth(size) - halfWidth(iconSize),
        iconYPosition,
      ),
    );

    positionChild(
      labelId,
      Offset(
        halfWidth(size) - halfWidth(labelSize),

        iconYPosition + iconSize.height,
      ),
    );
  }

  @override
  bool shouldRelayout(_NavigationDestinationLayoutDelegate oldDelegate) {
    return oldDelegate.animation != animation;
  }
}

class _StatusTransitionWidgetBuilder extends StatusTransitionWidget {
  const _StatusTransitionWidgetBuilder({
    required super.animation,
    required this.builder,
    // ignore: unused_element_parameter
    this.child,
  });

  final TransitionBuilder builder;

  final Widget? child;

  @override
  Widget build(BuildContext context) => builder(context, child);
}

class _CurvedAnimationBuilder extends StatefulWidget {
  const _CurvedAnimationBuilder({
    required this.animation,
    required this.curve,
    required this.reverseCurve,
    required this.builder,
  });

  final Animation<double> animation;
  final Curve curve;
  final Curve reverseCurve;
  final Widget Function(BuildContext, Animation<double>) builder;

  @override
  _CurvedAnimationBuilderState createState() => _CurvedAnimationBuilderState();
}

class _CurvedAnimationBuilderState extends State<_CurvedAnimationBuilder> {
  late AnimationStatus _animationDirection;
  AnimationStatus? _preservedDirection;

  @override
  void initState() {
    super.initState();
    _bindAnimation();
  }

  void _bindAnimation() {
    _animationDirection = widget.animation.status;
    _preservedDirection = widget.animation.isAnimating
        ? _animationDirection
        : null;
    widget.animation.addStatusListener(_updateStatus);
  }

  @override
  void didUpdateWidget(covariant _CurvedAnimationBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_updateStatus);
      _bindAnimation();
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_updateStatus);
    super.dispose();
  }

  void _updateStatus(AnimationStatus status) {
    final direction = status.isAnimating ? _preservedDirection ?? status : null;
    if (_animationDirection == status && _preservedDirection == direction) {
      return;
    }
    setState(() {
      _animationDirection = status;
      _preservedDirection = direction;
    });
  }

  @override
  Widget build(BuildContext context) {
    final shouldUseForwardCurve =
        (_preservedDirection ?? _animationDirection) != AnimationStatus.reverse;

    final Animation<double> curvedAnimation = CurveTween(
      curve: shouldUseForwardCurve ? widget.curve : widget.reverseCurve,
    ).animate(widget.animation);

    return widget.builder(context, curvedAnimation);
  }
}

const _indicatorDark = Color(0x15FFFFFF);
const _indicatorLight = Color(0x10000000);

class _NavigationBarDefaultsM3 extends NavigationBarThemeData {
  _NavigationBarDefaultsM3(this.context, {this.glass = false})
    : super(
        height: _kNavigationHeight,
        elevation: 3.0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      );

  final BuildContext context;
  final bool glass;
  late final _colors = Theme.of(context).colorScheme;
  late final _textTheme = Theme.of(context).textTheme;

  BorderSide get borderSide => _colors.isDark
      ? const BorderSide(color: Color(0x08FFFFFF))
      : const BorderSide(color: Color(0x08000000));

  @override
  Color? get backgroundColor => _colors.surfaceContainer;

  @override
  Color? get shadowColor => Colors.transparent;

  @override
  Color? get surfaceTintColor => Colors.transparent;

  @override
  WidgetStateProperty<IconThemeData?>? get iconTheme {
    return WidgetStateProperty.resolveWith((Set<WidgetState> states) {
      return IconThemeData(
        size: 24.0,
        color: states.contains(WidgetState.disabled)
            ? _colors.onSurfaceVariant.withValues(alpha: 0.38)
            : states.contains(WidgetState.selected)
            ? _colors.onSecondaryContainer
            : glass
            ? Color.lerp(_colors.onSurfaceVariant, _colors.onSurface, 0.38)
            : _colors.onSurfaceVariant,
      );
    });
  }

  @override
  Color? get indicatorColor {
    if (glass) {
      return _colors.isDark
          ? Color.alphaBlend(
              _colors.primary.withValues(alpha: .18),
              const Color(0xFFDCE4EE),
            ).withValues(alpha: .10)
          : Color.alphaBlend(
              _colors.primary.withValues(alpha: .08),
              const Color(0xFFF5F5F5),
            ).withValues(alpha: .68);
    }
    return _colors.isDark ? _indicatorDark : _indicatorLight;
  }

  BorderSide get indicatorBorderSide {
    if (!glass) return BorderSide.none;
    return _colors.isDark
        ? BorderSide(
            color: Colors.white.withValues(alpha: .24),
            width: 0.85,
          )
        : BorderSide(
            color: Colors.white.withValues(alpha: .88),
            width: 0.9,
          );
  }

  List<BoxShadow>? get indicatorShadows {
    if (!glass || _colors.isDark) return null;
    return [
      BoxShadow(
        color: _colors.shadow.withValues(alpha: .07),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ];
  }

  @override
  ShapeBorder? get indicatorShape => const StadiumBorder();

  @override
  WidgetStateProperty<TextStyle?>? get labelTextStyle {
    return WidgetStateProperty.resolveWith((Set<WidgetState> states) {
      final TextStyle style = _textTheme.labelMedium!;
      final color = states.contains(WidgetState.disabled)
          ? _colors.onSurfaceVariant.withValues(alpha: 0.38)
          : states.contains(WidgetState.selected) || glass
          ? _colors.onSurface
          : _colors.onSurfaceVariant;
      return style.copyWith(
        fontWeight: glass
            ? (states.contains(WidgetState.selected)
                  ? FontWeight.w600
                  : FontWeight.w500)
            : null,
        color: color,
      );
    });
  }

  @override
  EdgeInsetsGeometry? get labelPadding => const EdgeInsets.only(top: 2);
}
