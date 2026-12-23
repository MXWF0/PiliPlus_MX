import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/physics.dart';

/// The parent reserves both rows once, drives [collapse] from the visible
/// scroll position, and paints the only backdrop filter for both rows.
class MxDualToolbar extends StatefulWidget {
  const MxDualToolbar({
    super.key,
    required this.collapse,
    required this.toolbar,
    required this.controller,
    required this.labels,
    required this.onSelect,
    this.trailing,
    this.dismissOnScroll,
  });

  static const widthCurve = Cubic(.28, .12, .24, 1);

  final double collapse;
  final Widget toolbar;
  final TabController controller;
  final List<String> labels;
  final ValueChanged<int> onSelect;
  final Widget? trailing;
  final Listenable? dismissOnScroll;

  @override
  State<MxDualToolbar> createState() => _MxDualToolbarState();
}

class _MxDualToolbarState extends State<MxDualToolbar>
    with SingleTickerProviderStateMixin {
  late final _open = AnimationController(vsync: this);
  late int _lastIndex;
  double _labelDirection = 0;
  bool _expanded = false;

  void _expand(bool expand) {
    final target = expand ? 1.0 : 0.0;
    if (_expanded == expand) return;
    _expanded = expand;
    if (MediaQuery.disableAnimationsOf(context)) {
      _open.value = target;
    } else {
      final velocity = _open.velocity;
      _open
          .animateWith(
            SpringSimulation(
              const SpringDescription(mass: 1, stiffness: 440, damping: 36),
              _open.value,
              target,
              velocity,
            ),
          )
          .then((_) {
            if (mounted) _open.value = target;
          });
    }
  }

  @override
  void initState() {
    super.initState();
    _lastIndex = widget.controller.index;
    widget.controller.addListener(_closeOnSwipe);
    widget.dismissOnScroll?.addListener(_dismiss);
  }

  void _dismiss() {
    _expand(false);
  }

  void _closeOnSwipe() {
    final index = widget.controller.index;
    if (_lastIndex != index) {
      _labelDirection = index > _lastIndex ? 1 : -1;
      _lastIndex = index;
    }
    // A tab at the top takes over the full strip without a detour through
    // the compact pill. Close in place when the destination is scrolled.
    if (!widget.controller.indexIsChanging) _dismiss();
  }

  @override
  void didUpdateWidget(MxDualToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dismissOnScroll != oldWidget.dismissOnScroll) {
      oldWidget.dismissOnScroll?.removeListener(_dismiss);
      widget.dismissOnScroll?.addListener(_dismiss);
    }
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_closeOnSwipe);
      _lastIndex = widget.controller.index;
      widget.controller.addListener(_closeOnSwipe);
    }
    if (widget.collapse == 0 && oldWidget.collapse != 0) {
      _expanded = false;
      _open.value = 0;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_closeOnSwipe);
    widget.dismissOnScroll?.removeListener(_dismiss);
    _open.dispose();
    super.dispose();
  }

  Widget _strip(BuildContext context, ColorScheme scheme) {
    final count = widget.labels.length;
    final minCell = MediaQuery.textScalerOf(context).scale(14) * 2 + 15;
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scroll = constraints.maxWidth < minCell * count;
              return TabBar(
                controller: widget.controller,
                isScrollable: scroll,
                tabAlignment: scroll ? TabAlignment.center : TabAlignment.fill,
                dividerHeight: 0,
                dividerColor: Colors.transparent,
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                splashFactory: NoSplash.splashFactory,
                labelPadding: EdgeInsets.symmetric(horizontal: scroll ? 11 : 0),
                indicatorSize: TabBarIndicatorSize.tab,
                indicatorAnimation: TabIndicatorAnimation.elastic,
                indicator: ShapeDecoration(
                  shape: StadiumBorder(
                    side: BorderSide(
                      width: .8,
                      color: scheme.primary.withValues(alpha: .14),
                    ),
                  ),
                  color: scheme.primary.withValues(
                    alpha: scheme.brightness == Brightness.dark ? .20 : .105,
                  ),
                ),
                labelColor: scheme.primary,
                unselectedLabelColor: scheme.onSurface,
                labelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                tabs: [for (final label in widget.labels) Tab(text: label)],
                onTap: (index) {
                  if (!widget.controller.indexIsChanging) _dismiss();
                  widget.onSelect(index);
                },
              );
            },
          ),
        ),
        ?widget.trailing,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.of(context);
    final dark = scheme.brightness == Brightness.dark;
    final glass = AdvancedMaterials.isEnabled(context);
    final liquid = AdvancedMaterials.liquidEnabled(context);
    final tint = glass
        ? Color.lerp(
            AdvancedMaterials.tint(scheme),
            scheme.surfaceContainerHighest,
            .42,
          )!
        : scheme.surfaceContainerHigh;
    final fill = glass
        ? AdvancedMaterials.resolveOpacity(
            liquid ? .07 : .12,
            brightness: scheme.brightness,
          )
        : 1.0;
    final highlight = dark
        ? Colors.white.withValues(alpha: liquid ? .19 : .28)
        : Colors.white.withValues(alpha: liquid ? .54 : .9);
    final label = widget.labels[widget.controller.index];
    final collapse = widget.collapse;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - 24;
        final compactWidth = math.min(
          math.max(
            96.0,
            MediaQuery.textScalerOf(context).scale(16) * label.length + 60,
          ),
          math.max(0.0, width - 156),
        );
        return AnimatedBuilder(
          animation: _open,
          child: RepaintBoundary(child: _strip(context, scheme)),
          builder: (context, strip) {
            final fold = MxDualToolbar.widthCurve.transform(collapse);
            final compact = fold * (1 - _open.value);
            final span = lerpDouble(width, compactWidth, compact)!;
            final actions =
                1 -
                const Interval(
                      0,
                      .36,
                      curve: Curves.easeInOut,
                    ).transform(_open.value) *
                    const Interval(
                      0,
                      .38,
                      curve: Curves.easeInOut,
                    ).transform(collapse);
            final short = const Interval(
              .19,
              .46,
              curve: Curves.easeInOut,
            ).transform(compact);
            final detailed = 1 - short;
            // Start the compact title over the actual selected cell. As
            // other cells recede, carry it to the centre and reveal the arrow.
            final count = widget.labels.length;
            final index = widget.controller.index;
            final anchor = index / (count - 1);
            final stripWidth = width - 6 - (widget.trailing == null ? 0 : 48);
            final cell = stripWidth / count;
            final selected = 3 + (index + .5) * cell - (width - span) * anchor;
            final drift = const Interval(
              .3,
              .96,
              curve: Curves.easeInOut,
            ).transform(compact);
            final shift =
                cell < MediaQuery.textScalerOf(context).scale(14) * 2 + 15
                ? 0.0
                : (selected - span / 2) * (1 - drift);
            final arrow = const Interval(
              .42,
              .93,
              curve: Curves.easeOut,
            ).transform(compact);
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  top: -4,
                  child: IgnorePointer(
                    ignoring: actions < .95,
                    child: Opacity(opacity: actions, child: widget.toolbar),
                  ),
                ),
                PositionedDirectional(
                  start: 12,
                  bottom: 3,
                  width: span,
                  height: 40,
                  child: TapRegion(
                    onTapOutside: (_) {
                      _dismiss();
                    },
                    child: AdvancedMaterials.capsule(
                      context,
                      Material(
                        animationDuration: Duration.zero,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: glass ? highlight : scheme.outlineVariant,
                            width: .8,
                          ),
                        ),
                        color: tint.withValues(
                          alpha: liquid
                              ? AdvancedMaterials.lensTint(fill)
                              : fill,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            IgnorePointer(
                              ignoring: compact > .34,
                              child: ExcludeSemantics(
                                excluding: compact > .34,
                                child: Opacity(
                                  opacity: detailed,
                                  child: Offstage(
                                    offstage: detailed == 0,
                                    child: OverflowBox(
                                      minWidth: width,
                                      maxWidth: width,
                                      alignment: AlignmentDirectional(
                                        2 * anchor - 1,
                                        0,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(3),
                                        child: strip,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            IgnorePointer(
                              ignoring: compact <= .34,
                              child: ExcludeSemantics(
                                excluding: compact <= .34,
                                child: Opacity(
                                  opacity: short,
                                  child: MxPressMotion(
                                    child: InkWell(
                                      onTap: () => _expand(true),
                                      customBorder: const StadiumBorder(),
                                      child: Transform.translate(
                                        offset: Offset(
                                          Directionality.of(context) ==
                                                  TextDirection.rtl
                                              ? -shift
                                              : shift,
                                          0,
                                        ),
                                        child: Center(
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: AnimatedSwitcher(
                                                  duration:
                                                      MediaQuery.disableAnimationsOf(
                                                        context,
                                                      )
                                                      ? Duration.zero
                                                      : const Duration(
                                                          milliseconds: 220,
                                                        ),
                                                  switchInCurve:
                                                      Curves.easeOutCubic,
                                                  switchOutCurve:
                                                      Curves.easeInCubic,
                                                  transitionBuilder:
                                                      (
                                                        child,
                                                        animation,
                                                      ) => FadeTransition(
                                                        opacity: animation,
                                                        child: SlideTransition(
                                                          position: Tween<Offset>(
                                                            begin: Offset(
                                                              _labelDirection *
                                                                  .12,
                                                              0,
                                                            ),
                                                            end: Offset.zero,
                                                          ).animate(animation),
                                                          child: child,
                                                        ),
                                                      ),
                                                  child: Text(
                                                    label,
                                                    key: ValueKey(label),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: scheme.primary,
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              ClipRect(
                                                child: Align(
                                                  widthFactor: arrow,
                                                  child: Opacity(
                                                    opacity: arrow,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsetsDirectional.only(
                                                            start: 5,
                                                          ),
                                                      child: Icon(
                                                        Icons
                                                            .keyboard_arrow_down_rounded,
                                                        size: 19,
                                                        color: scheme.primary,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
