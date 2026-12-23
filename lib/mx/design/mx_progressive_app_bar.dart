import 'package:PiliPlus/common/widgets/sliver/sliver_pinned_header.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart'
    show BackdropFilterLayer, RenderProxyBox, RenderView;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

/// 连续渐进模糊栈：
/// - Impeller 支持下采用单 Pass 自定义 `.frag` 片元着色器实现真·可变半径模糊（Variable Blur），
///   模糊半径从底边 `0` 按平滑缓动曲线连续递增至顶部最大值；
/// - 非 Impeller 或着色器预热时，使用带独立羽化遮罩的高斯模糊层。
class MxContinuousBlurStack extends StatelessWidget {
  const MxContinuousBlurStack({
    super.key,
    required this.progress,
    this.blurRadius,
    this.featherExtent = 0,
    required this.overlay,
  });

  final double progress;
  final double? blurRadius;
  final double featherExtent;
  final Widget overlay;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    final maxRadiusLogical = AdvancedMaterials.resolveVariableBlurRadius(
      p,
      blurRadius: blurRadius,
    );
    if (maxRadiusLogical <= 0) return overlay;
    final maskOpacity = Curves.easeOut.transform(p);
    AdvancedMaterials.ensureVariableBlurShaderLoaded();

    return ValueListenableBuilder<ui.FragmentProgram?>(
      valueListenable: AdvancedMaterials.variableBlurProgram,
      builder: (context, program, _) {
        if (AdvancedMaterials.isVariableBlurSupported && program != null) {
          return ClipRect(
            child: _MxVariableBlurFilter(
              program: program,
              maxRadiusLogical: maxRadiusLogical,
              featherExtent: featherExtent,
              fallbackDpr: MediaQuery.devicePixelRatioOf(context),
              child: overlay,
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            if (!height.isFinite || height <= 0) {
              return overlay;
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                for (
                  var i = featherExtent > 0
                      ? AdvancedMaterials.progressiveBlurBandCount - 1
                      : 0;
                  i < AdvancedMaterials.progressiveBlurBandCount;
                  i++
                )
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: featherExtent > 0
                        ? height
                        : height *
                              AdvancedMaterials.progressiveBlurHeightRatios[i],
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: AdvancedMaterials.progressiveBlurAt(
                          p,
                          i,
                          blurRadius: blurRadius,
                        ),
                        child: CustomPaint(
                          painter: _ProgressiveBlurFeather(
                            fullStop: featherExtent > 0
                                ? (1 - featherExtent / height).clamp(0.0, 1.0)
                                : AdvancedMaterials
                                      .progressiveBlurMaskFullStops[i],
                            opacity: maskOpacity,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                overlay,
              ],
            );
          },
        );
      },
    );
  }
}

class _MxVariableBlurFilter extends SingleChildRenderObjectWidget {
  const _MxVariableBlurFilter({
    required this.program,
    required this.maxRadiusLogical,
    required this.featherExtent,
    required this.fallbackDpr,
    super.child,
  });

  final ui.FragmentProgram program;
  final double maxRadiusLogical;
  final double featherExtent;
  final double fallbackDpr;

  @override
  _RenderMxVariableBlurFilter createRenderObject(BuildContext context) =>
      _RenderMxVariableBlurFilter(
        program,
        maxRadiusLogical,
        featherExtent,
        fallbackDpr,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMxVariableBlurFilter renderObject,
  ) {
    renderObject
      ..program = program
      ..maxRadiusLogical = maxRadiusLogical
      ..featherExtent = featherExtent
      ..fallbackDpr = fallbackDpr;
  }
}

class _RenderMxVariableBlurFilter extends RenderProxyBox {
  _RenderMxVariableBlurFilter(
    this._program,
    this._maxRadiusLogical,
    this._featherExtent,
    this._fallbackDpr,
  );

  ui.FragmentProgram _program;
  set program(ui.FragmentProgram value) {
    if (_program == value) return;
    _program = value;
    _shader?.dispose();
    _shader = null;
    _cachedFilter = null;
    markNeedsPaint();
  }

  double _maxRadiusLogical;
  set maxRadiusLogical(double value) {
    if (_maxRadiusLogical == value) return;
    _maxRadiusLogical = value;
    markNeedsPaint();
  }

  double _fallbackDpr;
  set fallbackDpr(double value) {
    if (_fallbackDpr == value) return;
    _fallbackDpr = value;
    markNeedsPaint();
  }

  double _featherExtent;
  set featherExtent(double value) {
    if (_featherExtent == value) return;
    _featherExtent = value;
    _cachedFilter = null;
    markNeedsPaint();
  }

  ui.FragmentShader? _shader;
  ui.ImageFilter? _cachedFilter;
  double _lastTopPx = double.nan;
  double _lastBottomPx = double.nan;
  double _lastMaxRadiusPx = double.nan;

  @override
  BackdropFilterLayer? get layer => super.layer as BackdropFilterLayer?;

  @override
  bool get alwaysNeedsCompositing => child != null;

  double _resolveEffectiveDpr() {
    RenderObject? node = this;
    while (node != null) {
      if (node is RenderView) {
        return node.configuration.devicePixelRatio;
      }
      node = node.parent;
    }
    return _fallbackDpr;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }

    final dpr = _resolveEffectiveDpr();
    final topPx = localToGlobal(Offset.zero).dy * dpr;
    final bottomPx = localToGlobal(Offset(0, size.height)).dy * dpr;
    final maxRadiusPx = _maxRadiusLogical * dpr;

    _shader ??= _program.fragmentShader();
    if (_cachedFilter == null ||
        (topPx - _lastTopPx).abs() > 0.05 ||
        (bottomPx - _lastBottomPx).abs() > 0.05 ||
        (maxRadiusPx - _lastMaxRadiusPx).abs() > 0.05) {
      _shader!
        ..setFloat(2, topPx)
        ..setFloat(3, bottomPx)
        ..setFloat(4, maxRadiusPx)
        ..setFloat(
          5,
          bottomPx -
              localToGlobal(Offset(0, size.height - _featherExtent)).dy * dpr,
        );
      _cachedFilter = ui.ImageFilter.shader(
        _shader!,
        filterQuality: ui.FilterQuality.low,
      );
      _lastTopPx = topPx;
      _lastBottomPx = bottomPx;
      _lastMaxRadiusPx = maxRadiusPx;
    }

    assert(needsCompositing);
    final backdropLayer = (layer ??= BackdropFilterLayer())
      ..filter = _cachedFilter
      ..blendMode = BlendMode.srcOver;
    context.pushLayer(backdropLayer, super.paint, offset);
  }

  @override
  void dispose() {
    _shader?.dispose();
    _shader = null;
    _cachedFilter = null;
    super.dispose();
  }
}

class _ProgressiveBlurFeather extends CustomPainter {
  const _ProgressiveBlurFeather({
    required this.fullStop,
    required this.opacity,
  });

  final double fullStop;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (rect.isEmpty) return;
    const fadeSamples = 6;
    final stops = <double>[0.0, fullStop];
    final colors = <Color>[
      Colors.white.withValues(alpha: opacity),
      Colors.white.withValues(alpha: opacity),
    ];

    for (var k = 1; k <= fadeSamples; k++) {
      final t = k / fadeSamples;
      final stop = fullStop + (1.0 - fullStop) * t;
      final w = 0.5 * (1.0 + math.cos(math.pi * t));
      final alpha = k == fadeSamples ? 0.0 : opacity * w;
      stops.add(stop);
      colors.add(Colors.white.withValues(alpha: alpha));
    }

    // Sample the backdrop first. Apply the separately drawn mask only when
    // restoring it into the filter's offscreen layer, before srcOver.
    canvas
      ..saveLayer(rect, Paint()..blendMode = BlendMode.dstIn)
      ..drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            rect.topCenter,
            rect.bottomCenter,
            colors,
            stops,
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ProgressiveBlurFeather oldDelegate) =>
      oldDelegate.fullStop != fullStop || oldDelegate.opacity != opacity;
}

const _toolbarFeatherExtent = 28.0;

class MxProgressiveBlurBackdrop extends StatelessWidget {
  const MxProgressiveBlurBackdrop({
    super.key,
    required this.progressListenable,
    this.forceVisible = false,
    this.protectTitle = false,
    this.hasWallpaper = false,
  });

  final ValueListenable<double> progressListenable;
  final bool forceVisible;
  final bool protectTitle;
  final bool hasWallpaper;

  static const List<double> _baseStops = [
    0.0,
    0.16,
    0.34,
    0.52,
    0.70,
    0.86,
    1.0,
  ];
  static const List<double> _scrimStops = [0.0, 0.22, 0.46, 0.74, 1.0];

  /// 构建"主题背景柔焦渐变 + 顶部压暗 Scrim"双层非线性光学遮罩装饰，
  /// 统一用于首页、动态、我的与二级页顶栏，在保持底部完全透明收口的同时提升状态栏与标题可视度。
  static ({BoxDecoration base, BoxDecoration scrim}) buildTopScrimDecorations({
    required Color surface,
    required Brightness brightness,
    required double progress,
    required bool glass,
    bool wallpaper = false,
    Color? backing,
  }) {
    final p = progress.clamp(0.0, 1.0);
    final isDark = brightness == Brightness.dark;

    final Color baseColor;
    final List<double> baseAlphas;
    if (glass) {
      baseColor = isDark ? Color.lerp(surface, Colors.black, 0.50)! : surface;
      baseAlphas = isDark
          ? [wallpaper ? 0.80 : 0.88, 0.78, 0.60, 0.38, 0.19, 0.06, 0.0]
          : [wallpaper ? 0.74 : 0.80, 0.70, 0.54, 0.34, 0.17, 0.05, 0.0];
    } else {
      baseColor = surface;
      baseAlphas = const [0.95, 0.84, 0.66, 0.45, 0.24, 0.08, 0.0];
    }

    final baseColors = backing == null
        ? [for (final a in baseAlphas) baseColor.withValues(alpha: a * p)]
        : [
            for (var i = 0; i < baseAlphas.length - 1; i++)
              Color.lerp(
                backing,
                baseColor.withValues(alpha: baseAlphas[i]),
                p,
              )!,
            baseColor.withValues(alpha: 0.0),
          ];

    final List<double> scrimAlphas = glass
        ? (isDark
              ? const [0.34, 0.22, 0.10, 0.03, 0.0]
              : const [0.18, 0.12, 0.055, 0.015, 0.0])
        : (isDark
              ? const [0.24, 0.15, 0.07, 0.02, 0.0]
              : const [0.10, 0.06, 0.025, 0.005, 0.0]);

    final base = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: _baseStops,
        colors: baseColors,
      ),
    );
    final scrim = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: _scrimStops,
        colors: [
          for (final a in scrimAlphas) Colors.black.withValues(alpha: a * p),
        ],
      ),
    );
    return (base: base, scrim: scrim);
  }

  static Widget buildTopScrimOverlay({
    required Color surface,
    required Brightness brightness,
    required double progress,
    required bool glass,
    bool wallpaper = false,
    Color? backing,
  }) {
    final decorations = buildTopScrimDecorations(
      surface: surface,
      brightness: brightness,
      progress: progress,
      glass: glass,
      wallpaper: wallpaper,
      backing: backing,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: decorations.base,
          child: const SizedBox.expand(),
        ),
        DecoratedBox(
          decoration: decorations.scrim,
          child: const SizedBox.expand(),
        ),
      ],
    );
  }

  // Start diffusing at the status bar. Keep the lower title line legible
  // without painting a flat strip over the entire scrolling surface.
  static LinearGradient toolbarGradient(
    BuildContext context, {
    double progress = 1,
  }) {
    final scheme = ColorScheme.of(context);
    final glass = AdvancedMaterials.isEnabled(context);
    final liquid = glass && AdvancedMaterials.liquidEnabled(context);
    final weights = !glass
        ? const [1.0, .98, .94, .84, .52, .15, 0.0]
        : liquid
        ? const [.88, .78, .65, .54, .34, .10, 0.0]
        : const [.92, .83, .71, .59, .37, .12, 0.0];
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: const [0, .23, .46, .63, .77, .90, 1],
      colors: [
        for (final a in weights) scheme.surface.withValues(alpha: a * progress),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final glass = AdvancedMaterials.isEnabled(context);

    if (forceVisible) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final tint = scheme.surface.withValues(alpha: glass ? .96 : 1);
          final edge = (1 - _toolbarFeatherExtent / constraints.maxHeight)
              .clamp(0.0, 1.0);
          final overlay = DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, edge, 1],
                colors: [tint, tint, tint.withValues(alpha: 0)],
              ),
            ),
            child: const SizedBox.expand(),
          );
          return glass
              ? MxContinuousBlurStack(
                  progress: 1,
                  featherExtent: _toolbarFeatherExtent,
                  overlay: overlay,
                )
              : overlay;
        },
      );
    }
    return ValueListenableBuilder<double>(
      valueListenable: progressListenable,
      builder: (context, progress, _) {
        final p = progress.clamp(0.0, 1.0);
        if (p <= 0.001) {
          return const SizedBox.shrink();
        }

        final feather = protectTitle
            ? DecoratedBox(
                decoration: BoxDecoration(
                  gradient: toolbarGradient(context, progress: p),
                ),
                child: const SizedBox.expand(),
              )
            : buildTopScrimOverlay(
                surface: scheme.surface,
                brightness: scheme.brightness,
                progress: p,
                glass: glass,
                wallpaper: hasWallpaper,
              );

        if (!glass) {
          return feather;
        }

        return MxContinuousBlurStack(
          progress: p,
          featherExtent: protectTitle ? _toolbarFeatherExtent : 0,
          overlay: feather,
        );
      },
    );
  }
}

class MxToolbarSpacer extends StatelessWidget {
  const MxToolbarSpacer({super.key});
  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: SizedBox(height: MxProgressiveScaffold.topInsetOf(context)),
  );
}

/// One lens for the whole action group, including native popup triggers.
class MxToolbarActions extends StatelessWidget {
  const MxToolbarActions({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => MxCoverActions(
    child: Padding(
      padding: const EdgeInsetsDirectional.only(end: 12),
      child: Center(
        child: MxCapsuleIsland(
          children: [
            for (final action in children)
              IconButtonTheme(
                data: IconButtonThemeData(
                  style: IconButton.styleFrom(
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size.square(36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                child: action is MxIslandAction
                    ? action
                    : MxPressMotion(child: action),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Keep the original flexible space (including its Hero) mounted during
/// collapse. Only the pinned toolbar samples the scrolling list.
class MxCollectionHeader extends StatelessWidget {
  const MxCollectionHeader({
    super.key,
    required this.expandedHeight,
    required this.title,
    required this.flexibleSpace,
    required this.actions,
    this.leading,
    this.leadingWidth,
  });
  final double expandedHeight;
  final Widget? title;
  final Widget flexibleSpace;
  final List<Widget> actions;
  final Widget? leading;
  final double? leadingWidth;

  @override
  Widget build(BuildContext context) => SliverAppBar.medium(
    expandedHeight: expandedHeight,
    pinned: true,
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    leadingWidth: leadingWidth ?? 60,
    leading:
        leading ??
        const Padding(
          padding: EdgeInsetsDirectional.only(start: 12),
          child: Center(child: MxBackIsland()),
        ),
    titleSpacing: 4,
    title: title,
    actions: [MxToolbarActions(children: actions)],
    flexibleSpace: Builder(
      builder: (context) {
        final settings = context
            .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>()!;
        final progress =
            (1 - (settings.currentExtent - settings.minExtent) / 42).clamp(
              0.0,
              1.0,
            );
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            flexibleSpace,
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: settings.minExtent + _toolbarFeatherExtent,
              child: IgnorePointer(
                child: MxProgressiveBlurBackdrop(
                  protectTitle: true,
                  progressListenable: AlwaysStoppedAnimation(progress),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class MxProgressiveAppBar extends StatelessWidget {
  const MxProgressiveAppBar({
    super.key,
    this.title,
    this.leading,
    this.leadingWidth,
    this.automaticallyImplyLeading = true,
    this.actions,
    this.centerTitle = false,
    this.titleSpacing,
    this.bottom,
    this.scrollProgress,
    this.forceBlur = false,
  });

  final Widget? title;
  final Widget? leading;
  final double? leadingWidth;
  final bool automaticallyImplyLeading;
  final List<Widget>? actions;
  final bool centerTitle;
  final double? titleSpacing;
  final PreferredSizeWidget? bottom;
  final ValueListenable<double>? scrollProgress;
  final bool forceBlur;

  static final ValueNotifier<double> _zeroProgress = ValueNotifier(0.0);

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal == true;
    final showBackIsland =
        leading == null && automaticallyImplyLeading && canPop;

    final effectiveLeading =
        leading ??
        (showBackIsland
            ? const Padding(
                padding: EdgeInsetsDirectional.only(start: 12),
                child: Center(child: MxBackIsland()),
              )
            : null);

    final hasLeading = effectiveLeading != null;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: -_toolbarFeatherExtent,
          child: IgnorePointer(
            child: MxProgressiveBlurBackdrop(
              progressListenable: scrollProgress ?? _zeroProgress,
              protectTitle: true,
              forceVisible: forceBlur,
            ),
          ),
        ),
        AppBar(
          title: title,
          leading: effectiveLeading,
          leadingWidth: leadingWidth ?? (showBackIsland ? 60 : null),
          automaticallyImplyLeading: false,
          actions: actions,
          centerTitle: centerTitle,
          titleSpacing: titleSpacing ?? (hasLeading ? null : 16),
          bottom: bottom,
          systemOverlayStyle: isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
      ],
    );
  }
}

class MxProgressiveScaffold extends StatefulWidget {
  const MxProgressiveScaffold({
    super.key,
    this.title,
    this.leading,
    this.leadingWidth,
    this.automaticallyImplyLeading = true,
    this.actions,
    this.centerTitle = false,
    this.titleSpacing,
    this.bottom,
    this.fab,
    this.backgroundColor,
    this.forceBlur = false,
    required this.body,
  });

  final Widget? title;
  final Widget? leading;
  final double? leadingWidth;
  final bool automaticallyImplyLeading;
  final List<Widget>? actions;
  final bool centerTitle;
  final double? titleSpacing;
  final PreferredSizeWidget? bottom;
  final Widget? fab;
  final Color? backgroundColor;
  final bool forceBlur;
  final Widget body;

  static double topInsetOf(BuildContext context, {double bottomHeight = 0}) =>
      MediaQuery.viewPaddingOf(context).top + kToolbarHeight + bottomHeight;

  @override
  State<MxProgressiveScaffold> createState() => _MxProgressiveScaffoldState();
}

class _MxProgressiveScaffoldState extends State<MxProgressiveScaffold> {
  final ValueNotifier<double> _scrollProgress = ValueNotifier(0.0);

  @override
  void dispose() {
    _scrollProgress.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      final next = (notification.metrics.pixels / 32.0).clamp(0.0, 1.0);
      if ((_scrollProgress.value - next).abs() > 0.002) {
        _scrollProgress.value = next;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: widget.backgroundColor,
      child: ScaffoldLayout(
        extendBodyBehindAppBar: true,
        fab: widget.fab,
        appBar: MxProgressiveAppBar(
          title: widget.title,
          leading: widget.leading,
          leadingWidth: widget.leadingWidth,
          automaticallyImplyLeading: widget.automaticallyImplyLeading,
          actions: widget.actions,
          centerTitle: widget.centerTitle,
          titleSpacing: widget.titleSpacing,
          bottom: widget.bottom,
          scrollProgress: _scrollProgress,
          forceBlur: widget.forceBlur,
        ),
        body: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: widget.body,
        ),
      ),
    );
  }
}

/// The filter travels with the pinned controls, with no extra scroll extent.
class MxPinnedControls extends StatelessWidget {
  const MxPinnedControls({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) => SliverPinnedHeader(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: -_toolbarFeatherExtent,
            child: IgnorePointer(
              child: MxProgressiveBlurBackdrop(
                protectTitle: true,
                progressListenable: AlwaysStoppedAnimation(
                  (constraints.scrollOffset / 24).clamp(0.0, 1.0),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    ),
  );
}
