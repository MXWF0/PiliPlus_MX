import 'dart:async';
import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/rendering.dart'
    show BoxHitTestResult, RenderProxyBox, TransformLayer;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

class MxMenuOption<T> {
  const MxMenuOption({
    required this.value,
    required this.label,
    this.child,
    this.leading,
    this.destructive = false,
    this.enabled = true,
    this.onTap,
  });

  final T value;
  final String label;
  final Widget? child;
  final Widget? leading;
  final bool destructive;
  final bool enabled;
  final VoidCallback? onTap;
}

typedef MxPopoverSpringCurve = SurfaceMenuSpring;

Offset mxAnchorFromContext(
  BuildContext context, {
  Alignment alignment = Alignment.center,
}) {
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderBox ||
      !renderObject.attached ||
      !renderObject.hasSize) {
    return Offset.zero;
  }
  final size = renderObject.size;
  final local = alignment.alongSize(size);
  return renderObject.localToGlobal(local);
}

Future<T?> showMxPopoverMenu<T>({
  required BuildContext context,
  required Offset anchor,
  required List<MxMenuOption<T>> items,
  T? selectedValue,
  double minWidth = 176,
  double maxWidth = 260,
  double itemHeight = 46,
  EdgeInsetsGeometry? itemPadding,
  bool useRootNavigator = false,
  bool haptic = true,
  bool dismissOnScroll = true,
}) {
  if (haptic) {
    HapticFeedback.selectionClick();
  }
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final overlay = navigator.overlay?.context.findRenderObject();
  final localAnchor = overlay is RenderBox && overlay.attached
      ? overlay.globalToLocal(anchor)
      : anchor;
  final capturedTheme = InheritedTheme.capture(
    from: context,
    to: navigator.context,
  );
  return navigator.push<T>(
    _MxPopoverRoute<T>(
      anchor: localAnchor,
      items: items,
      selectedValue: selectedValue,
      minWidth: minWidth,
      maxWidth: maxWidth,
      itemHeight: itemHeight,
      itemPadding: itemPadding,
      wrapTheme: capturedTheme.wrap,
      barrierLabel: MaterialLocalizations.of(context).menuDismissLabel,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      dismissOnScroll: dismissOnScroll,
    ),
  );
}

class MxPopoverMenuItem extends StatelessWidget {
  const MxPopoverMenuItem({
    super.key,
    required this.height,
    required this.child,
  });

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: child,
    );
  }
}

class _MxAnchorOrigin {
  Alignment alignment = Alignment.topRight;
  bool openUp = false;
}

class _MxPopoverRoute<T> extends PopupRoute<T> {
  _MxPopoverRoute({
    required this.anchor,
    required this.items,
    required this.selectedValue,
    required this.minWidth,
    required this.maxWidth,
    required this.itemHeight,
    required this.itemPadding,
    required this.wrapTheme,
    required this.barrierLabel,
    required this.reduceMotion,
    required this.dismissOnScroll,
  });

  final Offset anchor;
  final List<MxMenuOption<T>> items;
  final T? selectedValue;
  final double minWidth;
  final double maxWidth;
  final double itemHeight;
  final EdgeInsetsGeometry? itemPadding;
  final Widget Function(Widget child) wrapTheme;
  @override
  final String barrierLabel;
  final bool reduceMotion;
  final bool dismissOnScroll;

  final _origin = _MxAnchorOrigin();
  late final _panelAnimation = ProxyAnimation(animation);
  double? _closingFrom;
  AnimationController? _swipeAnimation;
  bool _dismissed = false;
  bool _scrollDismissing = false;
  int? _scrollDismissPointer;
  bool _globalPointerAttached = false;

  @override
  Color? get barrierColor => Colors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : SurfaceMenuSpring.enter;

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : SurfaceMenuSpring.exit;

  @override
  bool didPop(T? result) {
    _closingFrom ??= _panelAnimation.value;
    return super.didPop(result);
  }

  void _detachGlobalPointer() {
    if (_globalPointerAttached) {
      WidgetsBinding.instance.pointerRouter.removeGlobalRoute(
        _handleGlobalPointer,
      );
      _globalPointerAttached = false;
    }
    _scrollDismissPointer = null;
  }

  void _handleGlobalPointer(PointerEvent event) {
    if (event.pointer != _scrollDismissPointer) return;
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _detachGlobalPointer();
      scheduleMicrotask(_dismiss);
    }
  }

  void _dismiss() {
    if (_dismissed || !isActive || (!isCurrent && !_scrollDismissing)) return;
    _dismissed = true;
    _detachGlobalPointer();
    if (isCurrent) {
      navigator?.pop();
    } else {
      navigator?.removeRoute(this);
    }
  }

  void _select(MxMenuOption<T> option) {
    if (_dismissed || _scrollDismissing || !isCurrent) return;
    _dismissed = true;
    _detachGlobalPointer();
    HapticFeedback.selectionClick();
    navigator?.pop(option.value);
    option.onTap?.call();
  }

  void _beginScrollDismiss(int? pointer) {
    if (_dismissed || _scrollDismissing || !isActive || !isCurrent) return;
    _scrollDismissing = true;
    _closingFrom = _panelAnimation.value;
    // Keep the route active until the gesture ends. Reversing the route's
    // own controller here would finalize it before Navigator has popped it.
    final swipe = _swipeAnimation = AnimationController(
      vsync: navigator!,
      duration: reverseTransitionDuration,
      value: _panelAnimation.value,
    );
    _panelAnimation.parent = swipe;
    swipe.reverse();
    if (pointer == null) {
      scheduleMicrotask(_dismiss);
      return;
    }
    _scrollDismissPointer = pointer;
    if (!_globalPointerAttached) {
      WidgetsBinding.instance.pointerRouter.addGlobalRoute(
        _handleGlobalPointer,
      );
      _globalPointerAttached = true;
    }
  }

  @override
  void dispose() {
    _detachGlobalPointer();
    _swipeAnimation?.dispose();
    super.dispose();
  }

  @override
  Widget buildModalBarrier() {
    if (!barrierDismissible || !dismissOnScroll) {
      return super.buildModalBarrier();
    }
    return _MxScrollThroughBarrier(
      barrierLabel: barrierLabel,
      onTapDismiss: _dismiss,
      onScrollDismiss: _beginScrollDismiss,
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final safePadding = MediaQuery.paddingOf(context);
    final panel = _MxPopoverPanel<T>(
      items: items,
      selectedValue: selectedValue,
      minWidth: minWidth,
      maxWidth: maxWidth,
      itemHeight: itemHeight,
      itemPadding: itemPadding,
      onSelect: _select,
      onSwipeDismiss: dismissOnScroll ? _beginScrollDismiss : null,
    );

    return wrapTheme(
      CustomSingleChildLayout(
        delegate: _MxPopoverLayoutDelegate(
          anchor: anchor,
          padding: safePadding,
          origin: _origin,
        ),
        child: AnimatedBuilder(
          animation: _panelAnimation,
          builder: (context, child) {
            final rawT = _panelAnimation.value.clamp(0.0, 1.0);
            final isReverse =
                animation.status == AnimationStatus.reverse ||
                animation.status == AnimationStatus.dismissed ||
                _scrollDismissing;
            // Reverse from the displayed spring pose, even during overshoot.
            // Switching directly to an exit curve at rawT would jump on pop.
            final start = _closingFrom ?? rawT;
            final remaining = start > 0 ? (rawT / start).clamp(0.0, 1.0) : 0.0;
            final scale = reduceMotion
                ? 1.0
                : SurfaceMenuSpring.scale(start, remaining);
            return IgnorePointer(
              ignoring: isReverse,
              child: _MxAnchorScaleTransform(
                origin: _origin,
                scale: scale,
                offsetY: -6.0 * (1 - scale.clamp(0.0, 1.0)),
                child: child,
              ),
            );
          },
          child: panel,
        ),
      ),
    );
  }
}

class _MxPopoverLayoutDelegate extends SingleChildLayoutDelegate {
  _MxPopoverLayoutDelegate({
    required this.anchor,
    required this.padding,
    required this.origin,
  });

  final Offset anchor;
  final EdgeInsets padding;
  final _MxAnchorOrigin origin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final maxH = math.max(
      120.0,
      constraints.maxHeight - padding.vertical - 24.0,
    );
    final maxW = math.max(
      120.0,
      constraints.maxWidth - padding.horizontal - 24.0,
    );
    return BoxConstraints(maxWidth: maxW, maxHeight: maxH);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minX = padding.left + 12.0;
    final maxX = math.max(
      minX,
      size.width - padding.right - childSize.width - 12.0,
    );
    final minY = padding.top + 12.0;
    final maxY = math.max(
      minY,
      size.height - padding.bottom - childSize.height - 12.0,
    );

    final dx = (anchor.dx - childSize.width + 24.0).clamp(minX, maxX);

    final belowSpace = size.height - padding.bottom - 12.0 - (anchor.dy + 6.0);
    final aboveSpace = (anchor.dy - 6.0) - (padding.top + 12.0);
    final openUp = belowSpace < childSize.height && aboveSpace > belowSpace;
    origin.openUp = openUp;

    final rawY = openUp
        ? (anchor.dy - childSize.height - 6.0)
        : (anchor.dy + 6.0);
    final dy = rawY.clamp(minY, maxY);

    final ax = childSize.width > 0
        ? (((anchor.dx - dx) / childSize.width) * 2.0 - 1.0).clamp(-0.92, 0.92)
        : 0.85;
    final ay = childSize.height > 0
        ? (((anchor.dy - dy) / childSize.height) * 2.0 - 1.0).clamp(-0.92, 0.92)
        : (openUp ? 0.92 : -0.92);
    origin.alignment = Alignment(ax, ay);

    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(_MxPopoverLayoutDelegate oldDelegate) {
    return oldDelegate.anchor != anchor || oldDelegate.padding != padding;
  }
}

class _MxAnchorScaleTransform extends SingleChildRenderObjectWidget {
  const _MxAnchorScaleTransform({
    required this.origin,
    required this.scale,
    required this.offsetY,
    super.child,
  });

  final _MxAnchorOrigin origin;
  final double scale;
  final double offsetY;

  @override
  _RenderMxAnchorScaleTransform createRenderObject(BuildContext context) {
    return _RenderMxAnchorScaleTransform(
      origin: origin,
      scale: scale,
      offsetY: offsetY,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMxAnchorScaleTransform renderObject,
  ) {
    renderObject
      ..origin = origin
      ..scale = scale
      ..offsetY = offsetY;
  }
}

class _RenderMxAnchorScaleTransform extends RenderProxyBox {
  _RenderMxAnchorScaleTransform({
    required this._origin,
    required this._scale,
    required this._offsetY,
  });

  _MxAnchorOrigin _origin;
  set origin(_MxAnchorOrigin value) {
    if (identical(_origin, value)) return;
    _origin = value;
    markNeedsPaint();
  }

  double _scale;
  set scale(double value) {
    if (_scale == value) return;
    _scale = value;
    markNeedsPaint();
  }

  double _offsetY;
  set offsetY(double value) {
    if (_offsetY == value) return;
    _offsetY = value;
    markNeedsPaint();
  }

  Matrix4 get _transform {
    if (_scale == 1.0 && _offsetY == 0.0) {
      return Matrix4.identity();
    }
    final pivot = _origin.alignment.alongSize(size);
    // The layout delegate resolves the opening side after build.
    final dy = _origin.openUp ? -_offsetY : _offsetY;
    return Matrix4.translationValues(pivot.dx, pivot.dy + dy, 0.0)
      ..multiply(Matrix4.diagonal3Values(_scale, _scale, 1.0))
      ..multiply(Matrix4.translationValues(-pivot.dx, -pivot.dy, 0.0));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_scale <= 0.05) return false;
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (BoxHitTestResult result, Offset transformed) {
        return super.hitTest(result, position: transformed);
      },
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (_scale == 1.0 && _offsetY == 0.0) {
      layer = null;
      context.paintChild(child!, offset);
      return;
    }
    final transform = _transform;
    layer = context.pushTransform(
      needsCompositing,
      offset,
      transform,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_transform);
  }
}

class _MxScrollThroughBarrier extends StatefulWidget {
  const _MxScrollThroughBarrier({
    required this.barrierLabel,
    required this.onTapDismiss,
    required this.onScrollDismiss,
  });

  final String barrierLabel;
  final VoidCallback onTapDismiss;
  final ValueChanged<int?> onScrollDismiss;

  @override
  State<_MxScrollThroughBarrier> createState() =>
      _MxScrollThroughBarrierState();
}

class _MxScrollThroughBarrierState extends State<_MxScrollThroughBarrier> {
  int? _activePointer;
  Offset? _downPosition;

  void _resetPointer(int pointer) {
    if (_activePointer == pointer) {
      _activePointer = null;
      _downPosition = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        if (_activePointer == null) {
          _activePointer = event.pointer;
          _downPosition = event.position;
        }
      },
      onPointerMove: (event) {
        if (event.pointer != _activePointer) return;
        final down = _downPosition;
        if (down == null) return;
        final delta = event.position - down;
        if (delta.dy.abs() > 8.0 || delta.distance > 14.0) {
          _resetPointer(event.pointer);
          widget.onScrollDismiss(event.pointer);
        }
      },
      onPointerSignal: (event) {
        if (event is PointerScrollEvent && event.scrollDelta.dy.abs() > 0) {
          widget.onScrollDismiss(null);
        }
      },
      onPointerUp: (event) => _resetPointer(event.pointer),
      onPointerCancel: (event) => _resetPointer(event.pointer),
      child: Semantics(
        label: widget.barrierLabel,
        button: true,
        onTap: widget.onTapDismiss,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: widget.onTapDismiss,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _MxPopoverPanel<T> extends StatefulWidget {
  const _MxPopoverPanel({
    required this.items,
    required this.selectedValue,
    required this.minWidth,
    required this.maxWidth,
    required this.itemHeight,
    required this.itemPadding,
    required this.onSelect,
    this.onSwipeDismiss,
  });

  final List<MxMenuOption<T>> items;
  final T? selectedValue;
  final double minWidth;
  final double maxWidth;
  final double itemHeight;
  final EdgeInsetsGeometry? itemPadding;
  final ValueChanged<MxMenuOption<T>> onSelect;
  final ValueChanged<int?>? onSwipeDismiss;

  @override
  State<_MxPopoverPanel<T>> createState() => _MxPopoverPanelState<T>();
}

class _MxPopoverPanelState<T> extends State<_MxPopoverPanel<T>> {
  final ScrollController _scrollController = ScrollController();
  int? _pointer;
  Offset? _downPosition;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _resetPointer(int pointer) {
    if (_pointer == pointer) {
      _pointer = null;
      _downPosition = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final glass = AdvancedMaterials.isEnabled(context);

    final dividerColor = colors.onSurface.withValues(alpha: 0.07);
    const shape = G2ShapeBorder(radius: WeekoStyle.dialogRadius);
    final effectivePadding =
        widget.itemPadding ?? const EdgeInsets.symmetric(horizontal: 18);

    final listContent = IntrinsicWidth(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minWidth,
          maxWidth: widget.maxWidth,
        ),
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) {
            if (widget.onSwipeDismiss != null && _pointer == null) {
              _pointer = event.pointer;
              _downPosition = event.position;
            }
          },
          onPointerMove: (event) {
            if (widget.onSwipeDismiss == null || event.pointer != _pointer) {
              return;
            }
            final down = _downPosition;
            if (down == null) return;
            final canScroll =
                _scrollController.hasClients &&
                _scrollController.position.maxScrollExtent > 0.5;
            if (!canScroll && (event.position.dy - down.dy).abs() > 20.0) {
              _resetPointer(event.pointer);
              widget.onSwipeDismiss!(event.pointer);
            }
          },
          onPointerUp: (event) => _resetPointer(event.pointer),
          onPointerCancel: (event) => _resetPointer(event.pointer),
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < widget.items.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(
                        height: 0.5,
                        thickness: 0.5,
                        color: dividerColor,
                      ),
                    ),
                  _buildRow(
                    context,
                    widget.items[i],
                    colors,
                    theme,
                    effectivePadding,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    final surfaceMaterial = Material(
      type: MaterialType.card,
      color: glass
          ? AdvancedMaterials.tint(colors)
          : colors.surfaceContainerHigh,
      elevation: glass ? (isDark ? 12 : 10) : 8,
      shadowColor: colors.shadow.withValues(alpha: isDark ? 0.45 : 0.14),
      surfaceTintColor: Colors.transparent,
      shape: glass
          ? shape
          : G2ShapeBorder(
              radius: WeekoStyle.dialogRadius,
              side: BorderSide(
                color: colors.outlineVariant.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
      clipBehavior: Clip.antiAlias,
      child: listContent,
    );

    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: glass
          ? SurfaceMaterial(
              kind: SurfaceMaterialKind.menu,
              material: surfaceMaterial,
            )
          : surfaceMaterial,
    );
  }

  Widget _buildRow(
    BuildContext context,
    MxMenuOption<T> option,
    ColorScheme colors,
    ThemeData theme,
    EdgeInsetsGeometry padding,
  ) {
    final isSelected =
        widget.selectedValue != null && option.value == widget.selectedValue;
    final Color? textColor;
    if (!option.enabled) {
      textColor = theme.disabledColor;
    } else if (option.destructive) {
      textColor = colors.error;
    } else if (isSelected) {
      textColor = colors.primary;
    } else {
      textColor = colors.onSurface;
    }

    final Widget titleWidget =
        option.child ??
        Text(
          option.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );

    final rowContent = Padding(
      padding: padding,
      child: DefaultTextStyle.merge(
        style: theme.textTheme.bodyMedium!.copyWith(
          color: textColor,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        ),
        child: IconTheme.merge(
          data: IconThemeData(
            size: 18,
            color: !option.enabled
                ? theme.disabledColor
                : option.destructive
                ? colors.error
                : isSelected
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: option.leading == null
                    ? titleWidget
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 10,
                        children: [
                          option.leading!,
                          Flexible(child: titleWidget),
                        ],
                      ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 12),
                Icon(Icons.check_rounded, size: 18, color: colors.primary),
              ],
            ],
          ),
        ),
      ),
    );

    return MxPopoverMenuItem(
      height: widget.itemHeight,
      child: InkWell(
        onTap: option.enabled ? () => widget.onSelect(option) : null,
        splashColor: colors.primary.withValues(alpha: 0.08),
        highlightColor: colors.primary.withValues(alpha: 0.06),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: rowContent,
        ),
      ),
    );
  }
}
