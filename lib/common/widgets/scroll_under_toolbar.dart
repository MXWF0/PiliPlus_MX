import 'dart:ui' show lerpDouble;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

class ToolbarWallpaper extends InheritedWidget {
  const ToolbarWallpaper({
    super.key,
    required this.visible,
    required super.child,
  });

  final bool visible;

  static bool isVisible(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ToolbarWallpaper>()?.visible ==
      true;

  @override
  bool updateShouldNotify(ToolbarWallpaper oldWidget) =>
      visible != oldWidget.visible;
}

/// Reserve the toolbar inside the scroll extent so the list starts below it
/// and can subsequently paint behind it without changing its scroll offset.
class ToolbarScrollInset extends InheritedWidget {
  const ToolbarScrollInset({
    super.key,
    required this.extent,
    required this.onLeadingExtent,
    this.onFloatingExtent,
    this.readableTint,
    required super.child,
  });

  final double extent;
  final ValueChanged<double> onLeadingExtent;
  final ValueChanged<double>? onFloatingExtent;
  final Color? readableTint;

  static ToolbarScrollInset? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ToolbarScrollInset>();

  @override
  bool updateShouldNotify(ToolbarScrollInset oldWidget) =>
      oldWidget.extent != extent ||
      oldWidget.onLeadingExtent != onLeadingExtent ||
      oldWidget.onFloatingExtent != onFloatingExtent ||
      oldWidget.readableTint != readableTint;
}

class ScrollUnderToolbar extends StatefulWidget {
  const ScrollUnderToolbar({
    super.key,
    required this.extent,
    required this.controller,
    required this.pages,
    required this.underlaps,
    required this.leadingSpaces,
    required this.toolbar,
    this.backdropGradient,
    this.keepBackdropAtTop = false,
    this.readableBackdrop = false,
    this.lockTabs = false,
    this.hitTestBehavior = HitTestBehavior.opaque,
    this.collapseExtent = 0,
    this.animateOffset,
    this.toolbarAtOffset,
    this.onVerticalDrag,
  });

  final double extent;
  final TabController controller;
  final List<Widget> pages;
  final Set<int> underlaps;
  final Map<int, double> leadingSpaces;
  final Widget toolbar;
  final LinearGradient? backdropGradient;
  final bool keepBackdropAtTop;

  /// Inset pages track gesture travel per tab. Pages
  /// with fixed, pinned headers keep using the supplied offset driver.
  final double collapseExtent;
  final bool readableBackdrop;
  final bool lockTabs;
  final HitTestBehavior hitTestBehavior;
  final Widget Function(Widget Function(double offset) builder)? animateOffset;
  final Widget Function(double offset)? toolbarAtOffset;
  final VoidCallback? onVerticalDrag;

  @override
  State<ScrollUnderToolbar> createState() => _ScrollUnderToolbarState();
}

class _ScrollUnderToolbarState extends State<ScrollUnderToolbar>
    with SingleTickerProviderStateMixin {
  static const _kFadeDistance = 36.0;

  final _offsets = <int, double>{};
  final _overlapChanged = ValueNotifier(0);
  late Listenable _headerChanges;
  bool _overlapScheduled = false;
  // Backdrop and header use separate progress. A direction change must travel
  // beyond a dead zone before it can reveal or hide the compact header.
  final _folds = <int, double>{};
  final _travel = <int, double>{};
  static const _directionDeadZone = 24.0;
  AnimationController? _settle;
  int? _settlingTab;
  ({int target, double position, Offset overlap})? _tapStart;
  Offset _visibleOverlap = Offset.zero;

  final _leadingExtents = <int, double>{};
  final _reportLeading = <int, ValueChanged<double>>{};
  final _floatingExtents = <int, double>{};
  final _reportFloating = <int, ValueChanged<double>>{};

  @override
  void initState() {
    super.initState();
    _bindHeaderChanges();
  }

  @override
  void didUpdateWidget(covariant ScrollUnderToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _tapStart = null;
      _visibleOverlap = Offset.zero;
      _settle?.stop();
      _travel.clear();
      _folds.clear();
      _offsets.clear();
      _leadingExtents.clear();
      _floatingExtents.clear();
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.keepBackdropAtTop != widget.keepBackdropAtTop) {
      _bindHeaderChanges();
    }
  }

  void _bindHeaderChanges() {
    _headerChanges = Listenable.merge([
      widget.controller,
      widget.controller.animation,
      _overlapChanged,
    ]);
  }

  void _notifyOverlap() {
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      _overlapChanged.value++;
    } else if (!_overlapScheduled) {
      _overlapScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _overlapScheduled = false;
        if (mounted) _overlapChanged.value++;
      });
    }
  }

  @override
  void dispose() {
    _settle?.dispose();
    _overlapChanged.dispose();
    super.dispose();
  }

  void _setFold(int index, double next) {
    next = next.clamp(0.0, 1.0);
    if (next == (_folds[index] ?? 0.0)) return;
    _folds[index] = next;
    _notifyOverlap();
  }

  void _trackFold(int index, ScrollNotification event) {
    final extent = widget.collapseExtent;
    if (extent <= 0 ||
        event.depth != 0 ||
        event.metrics.axisDirection != AxisDirection.down ||
        index != widget.controller.index) {
      return;
    }
    final before = event.metrics.extentBefore;
    if (event is ScrollStartNotification) {
      _settle?.stop();
      _travel[index] = 0;
      return;
    }
    if (before == 0) {
      if (_settlingTab == index) _settle?.stop();
      _travel[index] = 0;
      _setFold(index, 0);
      return;
    }
    if (event is ScrollUpdateNotification && !event.metrics.outOfRange) {
      final delta = event.scrollDelta ?? 0;
      if (delta == 0) return;
      final previous = _travel[index] ?? 0.0;
      final carried = previous.sign == delta.sign ? previous : 0.0;
      final travel = carried + delta;
      _travel[index] = travel;
      // Near the top, follow the finger from the last settled geometry.
      // Absolute scroll offsets can leave the header between labels at rest.
      final current = _folds[index] ?? 0.0;
      // Only resist small direction changes at rest. Reversing in flight
      // retraces the same path immediately, including during spring settling.
      final motion = before <= extent || (current > 0 && current < 1)
          ? delta.abs()
          : (travel.abs() - _directionDeadZone).clamp(0.0, double.infinity) -
                (carried.abs() - _directionDeadZone).clamp(
                  0.0,
                  double.infinity,
                );
      _setFold(index, current + motion * delta.sign / (extent * 1.6));
    } else if (event is ScrollEndNotification) {
      final current = _folds[index] ?? 0.0;
      final travel = _travel[index] ?? 0.0;
      _travel[index] = 0;
      if (current == 0 || current == 1) return;
      final target = before <= extent && (travel < 0 || before < extent / 2)
          ? 0.0
          : travel.abs() > _directionDeadZone
          ? (travel > 0 ? 1.0 : 0.0)
          : (current >= .5 ? 1.0 : 0.0);
      if (MediaQuery.disableAnimationsOf(context)) {
        _setFold(index, target);
        return;
      }
      _settlingTab = index;
      (_settle ??= AnimationController(vsync: this)
          ..addListener(() => _setFold(_settlingTab!, _settle!.value)))
        ..value = current
        // A critically damped, short response yields a natural landing without
        // driving the header beyond its bounds. A new drag stops the simulation.
        ..animateWith(
          SpringSimulation(
            const SpringDescription(mass: 1, stiffness: 440, damping: 38),
            current,
            target,
            0,
          ),
        ).then((_) {
          if (mounted) _setFold(index, target);
        });
    }
  }

  // x is the amount of content under the bar, y the collapsed fraction.
  Offset _overlapAt(int index) => widget.underlaps.contains(index)
      ? Offset(_offsets[index] ?? 0, _folds[index] ?? 0)
      : Offset(0, _folds[index] ?? 0);

  Offset _visibleTabOverlap() {
    final tabs = widget.controller;
    if (tabs.length < 2) return _overlapAt(tabs.index);
    final position = tabs.animation!.value;
    // Distant taps animate only the previous and requested pages, even
    // though the controller's numeric value traverses the indices between.
    if (tabs.indexIsChanging) {
      final target = tabs.index;
      if (_tapStart?.target != target) {
        _tapStart = (
          target: target,
          position: position,
          overlap: _visibleOverlap,
        );
      }
      final start = _tapStart!;
      final progress = target == start.position
          ? 1.0
          : ((position - start.position) / (target - start.position)).clamp(
              0.0,
              1.0,
            );
      return _visibleOverlap = Offset.lerp(
        start.overlap,
        _overlapAt(target),
        progress,
      )!;
    }
    _tapStart = null;
    final visible = position.clamp(0.0, tabs.length - 1.0);
    final start = visible.floor();
    return _visibleOverlap = Offset.lerp(
      _overlapAt(start),
      _overlapAt(visible.ceil()),
      visible - start,
    )!;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = theme.extension<SurfaceMaterialTheme>()?.enabled == true;
    final scheme = theme.colorScheme;
    final extent = widget.extent;
    final wallpaper = ToolbarWallpaper.isVisible(context);
    final backing = wallpaper ? Colors.transparent : scheme.surface;
    final readableTint = widget.readableBackdrop
        ? scheme.surface.withValues(
            alpha: scheme.brightness == Brightness.dark ? .93 : .88,
          )
        : null;
    final keepBackdropAtTop = widget.keepBackdropAtTop;
    final clearLens =
        keepBackdropAtTop &&
        widget.collapseExtent > 0 &&
        AdvancedMaterials.liquidEnabled(context);
    const homeFeatherExtent = 74.0;
    const tail = 34.0;
    const radius = 1.08;
    const veil = .90;
    final feather = keepBackdropAtTop ? homeFeatherExtent : 28.0;
    final canBlur =
        enabled && (!keepBackdropAtTop || Pref.advancedMaterialBlur > 0);
    final restingTint = keepBackdropAtTop && wallpaper
        ? enabled
              ? AdvancedMaterials.resolveOpacity(
                  .18,
                  brightness: scheme.brightness,
                )
              : .72
        : .35;

    Widget header(double offset, {double? overlap}) {
      final visibleHeight = (extent - _verticalOffset(offset)).clamp(
        0.0,
        extent,
      );
      final exposedLens = clearLens
          ? (1 - offset / widget.collapseExtent)
          : 0.0;
      return SizedBox(
        width: double.infinity,
        height: visibleHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: overlap == null
                  ? _headerChanges
                  : kAlwaysCompleteAnimation,
              builder: (context, _) {
                if (visibleHeight == 0) return const SizedBox.shrink();
                final progress =
                    overlap ?? (enabled ? _visibleTabOverlap().dx : 0.0);
                if (progress == 0 && !keepBackdropAtTop) {
                  return ColoredBox(color: backing);
                }
                final tintProgress = keepBackdropAtTop
                    ? lerpDouble(restingTint, 1, progress)!
                    : progress;
                // Keep the home filter mounted, but leave the first row
                // clear until the list scrolls under the toolbar.
                final useBlur = canBlur && (keepBackdropAtTop || progress > 0);
                final floatingExtent =
                    _floatingExtents[widget.controller.index] ?? 0.0;
                final joined = readableTint != null && floatingExtent > 0;
                final overflow = joined
                    ? 0.0
                    : keepBackdropAtTop
                    ? tail * progress
                    : feather;
                final fade = keepBackdropAtTop
                    ? lerpDouble(12, feather, progress)!
                    : 0.0;
                final backdropHeight = visibleHeight + overflow;
                final gradient = widget.backdropGradient;
                final overlay = readableTint != null
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [
                              0,
                              if (!joined) visibleHeight / backdropHeight,
                              1,
                            ],
                            colors: [
                              scheme.surface.withValues(alpha: .98),
                              Color.lerp(backing, readableTint, progress)!,
                              if (!joined) readableTint.withValues(alpha: 0),
                            ],
                          ),
                        ),
                        child: const SizedBox.expand(),
                      )
                    : keepBackdropAtTop
                    ? _homeBackdrop(
                        scheme,
                        (1 - fade / backdropHeight).clamp(0.0, 1.0),
                        tintProgress,
                        enabled,
                        exposedLens,
                        enabled ? veil : 1,
                      )
                    : gradient == null
                    ? MxProgressiveBlurBackdrop.buildTopScrimOverlay(
                        surface: scheme.surface,
                        brightness: scheme.brightness,
                        progress: tintProgress,
                        glass: enabled,
                        wallpaper: wallpaper,
                        backing: backing,
                      )
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: gradient.begin,
                            end: gradient.end,
                            stops: gradient.stops,
                            colors: [
                              for (final color in gradient.colors)
                                Color.lerp(
                                  backing.withValues(alpha: color.a),
                                  color,
                                  tintProgress,
                                )!,
                            ],
                          ),
                        ),
                        child: const SizedBox.expand(),
                      );
                return IgnorePointer(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        bottom: -overflow,
                        child: useBlur
                            ? MxContinuousBlurStack(
                                featherExtent: readableTint != null
                                    ? (joined ? 1.0 : feather)
                                    : gradient != null &&
                                          AdvancedMaterials
                                              .isVariableBlurSupported
                                    ? feather
                                    : fade,
                                progress: keepBackdropAtTop ? 1 : progress,
                                blurRadius: keepBackdropAtTop
                                    ? Pref.advancedMaterialBlur *
                                          radius *
                                          (1 - .30 * exposedLens)
                                    : null,
                                overlay: overlay,
                              )
                            : overlay,
                      ),
                      if (joined && scheme.brightness == Brightness.light)
                        Positioned(
                          top: visibleHeight + floatingExtent,
                          left: 0,
                          right: 0,
                          height: feather,
                          child: MxContinuousBlurStack(
                            featherExtent: feather,
                            progress: useBlur ? progress : 0,
                            overlay: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    readableTint,
                                    readableTint.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            Material(
              type: MaterialType.transparency,
              child: widget.toolbarAtOffset?.call(offset) ?? widget.toolbar,
            ),
          ],
        ),
      );
    }

    final pages = [
      for (final (index, page) in widget.pages.indexed)
        _buildPage(index, page, enabled ? extent : 0, readableTint),
    ];
    Widget adaptiveHeader(double legacyOffset) => AnimatedBuilder(
      animation: _headerChanges,
      builder: (_, _) {
        final tabs = widget.controller;
        // Pinned pages keep their own scroll driver. Remember its settled
        // state, then interpolate with underlapping neighbours instead of
        // replacing the entire header branch as soon as the index changes.
        if (!widget.underlaps.contains(tabs.index) &&
            !tabs.indexIsChanging &&
            (tabs.animation!.value - tabs.index).abs() < .001) {
          _folds[tabs.index] = (legacyOffset / widget.collapseExtent).clamp(
            0.0,
            1.0,
          );
        }
        final overlap = _visibleTabOverlap();
        return header(overlap.dy * widget.collapseExtent, overlap: overlap.dx);
      },
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.lockTabs)
          TabBarView(
            controller: widget.controller,
            physics: const NeverScrollableScrollPhysics(),
            children: pages,
          )
        else
          tabBarView(
            hitTestBehavior: widget.hitTestBehavior,
            controller: widget.controller,
            adaptiveHomeMotion: widget.collapseExtent > 0,
            children: pages,
          ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: enabled && widget.collapseExtent > 0
              ? widget.animateOffset?.call(adaptiveHeader) ?? adaptiveHeader(0)
              : widget.animateOffset?.call(header) ?? header(0),
        ),
      ],
    );
  }

  Widget _homeBackdrop(
    ColorScheme scheme,
    double edge,
    double progress,
    bool glass,
    double exposedLens,
    double veil,
  ) {
    final light = scheme.brightness == Brightness.light;
    final tint = AdvancedMaterials.tint(scheme);
    final surface = light
        ? Color.lerp(Colors.white, tint, .06)!
        : Color.lerp(scheme.surface, tint, .35)!;
    final top = glass
        ? AdvancedMaterials.resolveOpacity(
            light ? .44 : .38,
            brightness: scheme.brightness,
          )
        : 1.0;
    final channels = glass
        ? AdvancedMaterials.resolveOpacity(
            light ? .37 : .28,
            brightness: scheme.brightness,
          )
        : 1.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [
            0,
            edge,
            edge + (1 - edge) * .24,
            edge + (1 - edge) * .48,
            edge + (1 - edge) * .74,
            1,
          ],
          colors: [
            surface.withValues(alpha: (top * progress * veil).clamp(0.0, 1.0)),
            surface.withValues(
              alpha: ((channels - .21 * exposedLens) * progress * veil).clamp(
                0.0,
                1.0,
              ),
            ),
            surface.withValues(alpha: channels * progress * veil * .89),
            surface.withValues(alpha: channels * progress * veil * .58),
            surface.withValues(alpha: channels * progress * veil * .17),
            surface.withValues(alpha: 0),
          ],
        ),
      ),
      child: const SizedBox.expand(),
    );
  }

  // Move the second row up after the pill and search have made room.
  // Pinned content and the backdrop must use the same vertical trajectory.
  double _verticalOffset(double offset) {
    final extent = widget.collapseExtent;
    if (extent == 0) return offset;
    return extent *
        const Cubic(.68, .04, .72, 1).transform(
          (offset / extent).clamp(0.0, 1.0),
        );
  }

  Widget _buildPage(
    int index,
    Widget page,
    double extent,
    Color? readableTint,
  ) {
    final inset = widget.underlaps.contains(index) ? extent : 0.0;
    void report(ScrollMetrics metrics, int depth) {
      if (inset == 0 ||
          depth != 0 ||
          metrics.axisDirection != AxisDirection.down) {
        return;
      }
      final fadeDist = widget.collapseExtent > 0
          ? widget.collapseExtent
          : inset < _kFadeDistance
          ? inset
          : _kFadeDistance;
      if (fadeDist <= 0) return;
      final leading =
          (_leadingExtents[index] ?? 0) + (widget.leadingSpaces[index] ?? 0);
      final overlap = (metrics.extentBefore - leading).clamp(0.0, fadeDist);
      final progress = widget.collapseExtent > 0
          ? overlap / fadeDist
          : (16 * overlap / fadeDist).ceil() / 16.0;
      // Initialise restored scroll positions and always recover the exact
      // top boundary. Away from the top, gesture travel owns the fold.
      if (widget.collapseExtent > 0 &&
          (!_folds.containsKey(index) || metrics.extentBefore == 0)) {
        _setFold(
          index,
          (metrics.extentBefore / widget.collapseExtent).clamp(0.0, 1.0),
        );
      }
      if (progress == (_offsets[index] ?? 0)) return;
      _offsets[index] = progress;
      _notifyOverlap();
    }

    final content = ToolbarScrollInset(
      extent: inset,
      readableTint: inset > 0 ? readableTint : null,
      onFloatingExtent: readableTint == null || inset == 0
          ? null
          : _reportFloating.putIfAbsent(
              index,
              () => (extent) {
                final previous = _floatingExtents[index] ?? 0.0;
                _floatingExtents[index] = extent;
                if ((extent - previous).abs() > .01) _notifyOverlap();
              },
            ),
      onLeadingExtent: _reportLeading.putIfAbsent(
        index,
        () =>
            (extent) => _leadingExtents[index] = extent,
      ),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          report(notification.metrics, notification.depth);
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollStartNotification &&
                notification.dragDetails != null &&
                notification.depth == 0 &&
                notification.metrics.axisDirection == AxisDirection.down &&
                index == widget.controller.index) {
              widget.onVerticalDrag?.call();
            }
            if (inset > 0) _trackFold(index, notification);
            report(notification.metrics, notification.depth);
            return false;
          },
          child: page,
        ),
      ),
    );
    if (inset > 0) return content;
    // Pages without a scrollable leading inset start below the visible header.
    Widget pad(double offset) => Padding(
      padding: EdgeInsets.only(
        top: (widget.extent - _verticalOffset(offset)).clamp(0, widget.extent),
      ),
      child: content,
    );
    return widget.animateOffset?.call(pad) ?? pad(0);
  }
}

/// Use a single backdrop for the title and tabs. Each page reports its
/// own scroll offset so a tab change never borrows the previous list's blur.
class MxTabbedToolbar extends StatelessWidget {
  const MxTabbedToolbar({
    super.key,
    required this.title,
    required this.tabs,
    required this.pages,
    this.actions,
    this.hitTestBehavior = HitTestBehavior.opaque,
  });
  final Widget title;
  final TabBar tabs;
  final List<Widget>? actions;
  final List<Widget> pages;
  final HitTestBehavior hitTestBehavior;

  @override
  Widget build(BuildContext context) => ScrollUnderToolbar(
    extent: MxProgressiveScaffold.topInsetOf(
      context,
      bottomHeight: tabs.preferredSize.height,
    ),
    controller: tabs.controller ?? DefaultTabController.of(context),
    pages: pages,
    hitTestBehavior: hitTestBehavior,
    underlaps: {for (var i = 0; i < pages.length; i++) i},
    leadingSpaces: const {},
    backdropGradient: MxProgressiveBlurBackdrop.toolbarGradient(context),
    toolbar: MxProgressiveAppBar(title: title, actions: actions, bottom: tabs),
  );
}

class ToolbarInsetSliver extends StatelessWidget {
  const ToolbarInsetSliver({super.key});
  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: SizedBox(height: ToolbarScrollInset.of(context)?.extent ?? 0),
  );
}

class MxTabStrip extends StatelessWidget {
  const MxTabStrip({
    super.key,
    required this.tabs,
    required this.pages,
    this.actions,
    this.lockTabs = false,
  });
  final TabBar tabs;
  final Widget? actions;
  final List<Widget> pages;
  final bool lockTabs;
  @override
  Widget build(BuildContext context) => ScrollUnderToolbar(
    extent: tabs.preferredSize.height,
    controller: tabs.controller ?? DefaultTabController.of(context),
    lockTabs: lockTabs,
    pages: pages,
    toolbar: actions == null
        ? tabs
        : Row(
            children: [
              Expanded(child: tabs),
              actions!,
            ],
          ),
    underlaps: {for (var i = 0; i < pages.length; i++) i},
    leadingSpaces: const {},
    backdropGradient: MxProgressiveBlurBackdrop.toolbarGradient(context),
  );
}
