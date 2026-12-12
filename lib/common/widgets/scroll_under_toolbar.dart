import 'dart:ui' show lerpDouble;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/scheduler.dart';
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
    this.animateOffset,
    this.toolbarAtOffset,
  });

  final double extent;
  final TabController controller;
  final List<Widget> pages;
  final Set<int> underlaps;
  final Map<int, double> leadingSpaces;
  final Widget toolbar;
  final LinearGradient? backdropGradient;
  final bool keepBackdropAtTop;
  final bool readableBackdrop;
  final Widget Function(Widget Function(double offset) builder)? animateOffset;
  final Widget Function(double offset)? toolbarAtOffset;

  @override
  State<ScrollUnderToolbar> createState() => _ScrollUnderToolbarState();
}

class _ScrollUnderToolbarState extends State<ScrollUnderToolbar> {
  static const _kFadeDistance = 36.0;

  final _offsets = <int, double>{};
  final _overlapChanged = ValueNotifier(0);
  late Listenable _headerChanges;
  bool _overlapScheduled = false;
  ({int target, double position, double overlap})? _tapStart;
  double _visibleOverlap = 0;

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
      _visibleOverlap = 0;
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
      if (widget.keepBackdropAtTop) widget.controller.animation,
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
    _overlapChanged.dispose();
    super.dispose();
  }

  double _overlapAt(int index) =>
      widget.underlaps.contains(index) ? _offsets[index] ?? 0 : 0;

  double _homeOverlap() {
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
      return _visibleOverlap = lerpDouble(
        start.overlap,
        _overlapAt(target),
        progress,
      )!;
    }
    _tapStart = null;
    final visible = position.clamp(0.0, tabs.length - 1.0);
    final start = visible.floor();
    return _visibleOverlap = lerpDouble(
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
    const homeFeatherExtent = 32.0;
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

    Widget header(double offset) {
      final visibleHeight = (extent - offset).clamp(0.0, extent);
      return SizedBox(
        width: double.infinity,
        height: visibleHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _headerChanges,
              builder: (context, _) {
                if (visibleHeight == 0) return const SizedBox.shrink();
                final progress = enabled
                    ? (keepBackdropAtTop
                          ? _homeOverlap()
                          : _overlapAt(widget.controller.index))
                    : 0.0;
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
                    ? feather * progress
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
                                Color.lerp(backing, color, tintProgress)!,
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
                                    : fade,
                                progress: keepBackdropAtTop ? 1 : progress,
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

    return Stack(
      fit: StackFit.expand,
      children: [
        tabBarView(
          controller: widget.controller,
          children: [
            for (final (index, page) in widget.pages.indexed)
              _buildPage(index, page, enabled ? extent : 0, readableTint),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: widget.animateOffset?.call(header) ?? header(0),
        ),
      ],
    );
  }

  Widget _homeBackdrop(
    ColorScheme scheme,
    double edge,
    double progress,
    bool glass,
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
          stops: [0, edge, (edge + 1) / 2, 1],
          colors: [
            surface.withValues(alpha: top * progress),
            surface.withValues(alpha: channels * progress),
            surface.withValues(alpha: channels * progress * .5),
            surface.withValues(alpha: 0),
          ],
        ),
      ),
      child: const SizedBox.expand(),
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
      final fadeDist = inset < _kFadeDistance ? inset : _kFadeDistance;
      if (fadeDist <= 0) return;
      final leading =
          (_leadingExtents[index] ?? 0) + (widget.leadingSpaces[index] ?? 0);
      final overlap = (metrics.extentBefore - leading).clamp(0.0, fadeDist);
      final progress = (16 * overlap / fadeDist).ceil() / 16.0;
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
        top: (widget.extent - offset).clamp(0, widget.extent),
      ),
      child: content,
    );
    return widget.animateOffset?.call(pad) ?? pad(0);
  }
}
