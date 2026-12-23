import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/mx/design/liquid_glass.dart';
import 'package:PiliPlus/utils/soft_dynamic_colors.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AdvancedMaterials {
  static const double defaultBlur = 14.0;
  static const double minBlur = 0.0;
  static const double maxBlur = 30.0;

  static _AcrylicBlurCache? _savedBlur;
  static _AcrylicBlurCache? _draftBlur;

  static _AcrylicBlurCache _filters([double? radius]) {
    final value = radius ?? Pref.advancedMaterialBlur;
    final cache = radius == null ? _savedBlur : _draftBlur;
    if (cache != null && cache.radius == value) return cache;
    final filters = _AcrylicBlurCache(value);
    if (radius == null) {
      _savedBlur = filters;
    } else {
      _draftBlur = filters;
    }
    return filters;
  }

  static ui.ImageFilter get overlayBlur => _filters().overlay;

  static ui.ImageFilter get floatingBarBlur => _filters().floating;

  static final ValueNotifier<ui.ImageShader?> _noiseShader =
      ValueNotifier<ui.ImageShader?>(null);
  static bool _noiseRequested = false;

  static void _ensureNoiseShader() {
    if (_noiseRequested) return;
    _noiseRequested = true;
    const size = 64;
    final pixels = Uint8List(size * size * 4);
    var seed = 0x9E3779B9;
    for (var i = 0; i < size * size; i++) {
      seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF;
      final v = (seed >> 24) & 0xFF;
      final offset = i * 4;
      pixels[offset] = v;
      pixels[offset + 1] = v;
      pixels[offset + 2] = v;
      pixels[offset + 3] = 255;
    }
    ui.decodeImageFromPixels(
      pixels,
      size,
      size,
      ui.PixelFormat.rgba8888,
      (image) {
        _noiseShader.value = ui.ImageShader(
          image,
          TileMode.repeated,
          TileMode.repeated,
          Float64List.fromList(const [
            1,
            0,
            0,
            0,
            0,
            1,
            0,
            0,
            0,
            0,
            1,
            0,
            0,
            0,
            0,
            1,
          ]),
        );
      },
    );
  }

  static const String variableBlurShaderAsset = 'shaders/variable_blur.frag';
  static const double variableBlurRadiusMultiplier = 1.65;
  static final ValueNotifier<ui.FragmentProgram?> variableBlurProgram =
      ValueNotifier<ui.FragmentProgram?>(null);
  static bool _variableBlurLoadStarted = false;

  static bool get isVariableBlurSupported =>
      ui.ImageFilter.isShaderFilterSupported;

  static double resolveVariableBlurRadius(
    double progress, {
    double? blurRadius,
  }) {
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0) return 0.0;
    final radius = (blurRadius ?? Pref.advancedMaterialBlur).clamp(
      minBlur,
      maxBlur,
    );
    return radius * variableBlurRadiusMultiplier * p;
  }

  static void ensureVariableBlurShaderLoaded() {
    if (!isVariableBlurSupported || _variableBlurLoadStarted) return;
    _variableBlurLoadStarted = true;
    ui.FragmentProgram.fromAsset(variableBlurShaderAsset).then(
      (program) {
        variableBlurProgram.value = program;
      },
      onError: (Object error, StackTrace stackTrace) {
        _variableBlurLoadStarted = false;
        debugPrint('Failed to load $variableBlurShaderAsset: $error');
      },
    );
  }

  static const int progressiveBlurBandCount = 4;
  static const List<double> progressiveBlurHeightRatios = [
    1.00,
    0.84,
    0.66,
    0.48,
  ];
  static const List<double> progressiveBlurMaskFullStops = [
    0.52,
    0.38,
    0.28,
    0.15,
  ];

  static ui.ImageFilter blurAt(double progress) {
    return _filters().toolbarAt(progress);
  }

  static ui.ImageFilter progressiveBlurAt(
    double progress,
    int band, {
    double? blurRadius,
  }) => _filters(blurRadius).progressiveAt(progress, band);

  static bool isEnabled(BuildContext context) =>
      Theme.of(context).extension<SurfaceMaterialTheme>()?.enabled == true;

  static bool liquidEnabled(BuildContext context) =>
      isEnabled(context) &&
      isVariableBlurSupported &&
      Pref.liquidGlass &&
      opacitySettingFor(Theme.of(context).brightness) < 1;

  static Widget capsule(
    BuildContext context,
    Widget child, {
    bool enabled = true,
  }) {
    if (!enabled || !liquidEnabled(context)) return child;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LiquidGlass(
        shape: const StadiumBorder(),
        dark: Theme.of(context).brightness == Brightness.dark,
        blur: Pref.advancedMaterialBlur,
        fallback: floatingBarBlur,
        child: child,
      ),
    );
  }

  static BorderSide glassBorderSide(Brightness brightness) =>
      brightness == Brightness.dark
      ? const BorderSide(color: Color(0x26FFFFFF), width: 0.9)
      : const BorderSide(color: Color(0x18000000), width: 0.9);

  static ShapeBorder withGlassBorder(
    ShapeBorder shape,
    Brightness brightness,
  ) => shape is OutlinedBorder && shape.side == BorderSide.none
      ? shape.copyWith(side: glassBorderSide(brightness))
      : shape;

  static Widget wrapAcrylicOverlay({
    required ShapeBorder shape,
    required Brightness brightness,
    Color? outlineColor,
    required Widget child,
  }) {
    _ensureNoiseShader();
    return CustomPaint(
      painter: _AcrylicFillPainter(
        shape: shape,
        brightness: brightness,
      ),
      foregroundPainter: _AcrylicRimPainter(
        shape: shape,
        brightness: brightness,
        outlineColor: outlineColor,
      ),
      child: child,
    );
  }

  static Color tint(ColorScheme scheme) {
    final accent = Pref.softDynamicColors
        ? scheme.primary
        : SoftDynamicColors.softenPrimary(scheme);
    if (scheme.brightness == Brightness.dark) {
      final base = scheme.surface == Colors.black
          ? const Color(0xFF181C24)
          : Color.lerp(scheme.surface, const Color(0xFF1A1E26), .25)!;
      return Color.lerp(base, accent, .07)!;
    }
    return Color.lerp(
      scheme.surface,
      accent,
      .06,
    )!;
  }

  static const double defaultLightOpacity = 0.50;
  static const double defaultDarkOpacity = 0.55;
  static const double defaultOpacity = defaultLightOpacity;
  static const double minOpacity = 0.20;
  static const double maxOpacity = 1.00;

  static double defaultOpacityFor(Brightness brightness) =>
      brightness == Brightness.dark ? defaultDarkOpacity : defaultLightOpacity;

  // Glass gets its contrast from the sampled image. Keep the opaque end of
  // the slider, but avoid painting half the lens over with the acrylic tint.
  static double lensTint(double alpha) => alpha * (.18 + .82 * alpha * alpha);

  static double opacitySettingFor(Brightness brightness) =>
      brightness == Brightness.dark
      ? Pref.advancedMaterialDarkOpacity
      : Pref.advancedMaterialLightOpacity;

  static double resolveOpacity(
    double offset, {
    Brightness brightness = Brightness.light,
    double? setting,
  }) {
    final value = (setting ?? opacitySettingFor(brightness))
        .clamp(minOpacity, maxOpacity)
        .toDouble();
    if (value >= maxOpacity) return 1.0;
    final scale =
        ((maxOpacity - value) / (maxOpacity - defaultOpacityFor(brightness)))
            .clamp(0.0, 1.0);
    return (value + offset * scale).clamp(minOpacity, 1.0);
  }

  static double innerCardOpacity(Brightness brightness, [double? setting]) {
    final isDark = brightness == Brightness.dark;
    final def = defaultOpacityFor(brightness);
    final value = (setting ?? opacitySettingFor(brightness))
        .clamp(minOpacity, maxOpacity)
        .toDouble();
    final base = isDark ? .075 : .36;
    if (value == def) return base;
    if (value < def) {
      final t = (value - minOpacity) / (def - minOpacity);
      final low = isDark ? .04 : .18;
      return low + (base - low) * t;
    }
    final t = (value - def) / (maxOpacity - def);
    final high = isDark ? .14 : .82;
    return base + (high - base) * t;
  }

  static double toolbarOpacity(Brightness brightness) =>
      resolveOpacity(0.02, brightness: brightness);

  static const playerMenuColor = Color(0xD91A1C1E);
  static const minPlayerOpacity = .68;
  static const _darkSheen = .08;
  static const _darkNoise = .034;

  static ThemeData playerTheme(ThemeData theme, {required bool enabled}) =>
      theme.copyWith(
        extensions: [
          ...theme.extensions.values,
          AdvancedMaterials.theme(
            theme.colorScheme,
            enabled: enabled,
            playerOverlay: true,
          ),
        ],
      );

  static double _playerOpacity(
    Color tint,
    Color foreground,
    double opacity, {
    required double cardOpacity,
  }) {
    final wash = 1 - (1 - _darkSheen) * (1 - _darkNoise) * (1 - cardOpacity);
    // Leave room for channel rounding during compositing.
    final maxLuminance = (foreground.computeLuminance() + .05) / 4.6 - .05;
    double luminanceAt(double alpha) => Color.alphaBlend(
      Colors.white.withValues(alpha: wash),
      Color.alphaBlend(tint.withValues(alpha: alpha), Colors.white),
    ).computeLuminance();

    var low = math.max(minPlayerOpacity, opacity);
    if (luminanceAt(low) <= maxLuminance) return low;
    // Bound the contrast against a white video frame, including the sheen
    // and the translucent card when a panel layers its controls.
    var high = 1.0;
    for (var i = 0; i < 10; i++) {
      final midpoint = (low + high) / 2;
      if (luminanceAt(midpoint) <= maxLuminance) {
        high = midpoint;
      } else {
        low = midpoint;
      }
    }
    return high;
  }

  static SurfaceMaterialTheme theme(
    ColorScheme scheme, {
    bool? enabled,
    bool playerOverlay = false,
    double? opacitySetting,
    double? blurRadius,
  }) {
    final glassEnabled = enabled ?? Pref.advancedMaterials;
    final color = tint(scheme);
    return SurfaceMaterialTheme(
      enabled: glassEnabled,
      builder: (context, kind, material) {
        // Transparent sheets deliberately delegate their surface to their body.
        if (material.color == Colors.transparent ||
            material.type == MaterialType.transparency) {
          return material;
        }
        var progress = 1.0;
        if (kind == SurfaceMaterialKind.appBar && glassEnabled) {
          final settings = context
              .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
          if (settings != null && settings.maxExtent > settings.minExtent) {
            // DynamicSliverAppBar measures its expanded height on first layout.
            progress = settings.maxExtent.isInfinite
                ? 0
                : ((settings.maxExtent - settings.currentExtent) /
                          (settings.maxExtent - settings.minExtent))
                      .clamp(0.0, 1.0);
          }
        }
        // Small floating controls expose more background. Text-heavy panels
        // retain slight layered step-up backing, with the same tint and blur.
        final isDark = scheme.brightness == Brightness.dark;
        final appBar = kind == SurfaceMaterialKind.appBar;
        final floating =
            kind == SurfaceMaterialKind.navigationBar ||
            kind == SurfaceMaterialKind.floatingActionButton;
        final offset = switch (kind) {
          SurfaceMaterialKind.appBar || SurfaceMaterialKind.menu => .02,
          SurfaceMaterialKind.navigationBar ||
          SurfaceMaterialKind.floatingActionButton => 0.0,
          SurfaceMaterialKind.bottomSheet => .04,
          SurfaceMaterialKind.dialog => .10,
        };
        var opacity = resolveOpacity(
          offset,
          brightness: scheme.brightness,
          setting: opacitySetting,
        );
        // Player menus explicitly use dark surfaces with white labels even
        // when the surrounding page is light. Keep that existing dark palette
        // with a contrast floor so white labels remain crisp over bright video.
        if (kind == SurfaceMaterialKind.menu &&
            scheme.brightness == Brightness.light &&
            material.color != null &&
            ThemeData.estimateBrightnessForColor(material.color!) ==
                Brightness.dark) {
          final dark = ThemeUtils.darkTheme;
          return Theme(
            data: dark,
            child: AdvancedMaterials.theme(
              dark.colorScheme,
              enabled: glassEnabled,
              playerOverlay: true,
              opacitySetting: opacitySetting,
              blurRadius: blurRadius,
            ).builder(context, kind, material),
          );
        }
        if (glassEnabled &&
            isDark &&
            (playerOverlay ||
                kind == SurfaceMaterialKind.bottomSheet ||
                kind == SurfaceMaterialKind.menu &&
                    material.color == playerMenuColor)) {
          final layered =
              kind == SurfaceMaterialKind.bottomSheet ||
              kind == SurfaceMaterialKind.dialog;
          opacity = _playerOpacity(
            color,
            layered ? scheme.onSurface : Colors.white,
            opacity,
            cardOpacity: layered
                ? innerCardOpacity(scheme.brightness, opacitySetting)
                : 0,
          );
        }
        final baseShape = material.shape ?? const RoundedRectangleBorder();
        final liquid =
            glassEnabled &&
            !appBar &&
            !playerOverlay &&
            isVariableBlurSupported &&
            Pref.liquidGlass &&
            opacity < 1;
        if (liquid && floating) opacity = lensTint(opacity);
        if (liquid && !floating && material.color != playerMenuColor) {
          opacity = (opacity + lensTint(opacity)) / 2;
        }
        final useGlassOverlay =
            glassEnabled &&
            progress > 0 &&
            !appBar &&
            !liquid &&
            material.child != null;
        final body = useGlassOverlay
            ? wrapAcrylicOverlay(
                shape: baseShape,
                brightness: scheme.brightness,
                outlineColor: scheme.onSurface,
                child: material.child!,
              )
            : material.child;
        final hasBackdrop = glassEnabled && progress > 0;
        final foreground = Material(
          key: hasBackdrop ? null : material.key,
          type: material.type,
          color: glassEnabled
              ? color.withValues(alpha: opacity * progress)
              : (material.color ?? scheme.surface).withValues(alpha: 1),
          elevation: glassEnabled ? 0 : material.elevation,
          shadowColor: material.shadowColor,
          surfaceTintColor: glassEnabled
              ? Colors.transparent
              : material.surfaceTintColor,
          shape: baseShape,
          clipBehavior: hasBackdrop ? Clip.none : material.clipBehavior,
          textStyle: material.textStyle,
          borderOnForeground: material.borderOnForeground,
          animationDuration: material.animationDuration,
          animateColor: material.animateColor,
          child: body,
        );
        if (!hasBackdrop) return foreground;
        final filters = _filters(blurRadius);
        final blurFilter = appBar
            ? filters.toolbarAt(progress)
            : (floating ? filters.floating : filters.overlay);
        return PhysicalShape(
          key: material.key,
          clipper: ShapeBorderClipper(shape: baseShape),
          clipBehavior: Clip.antiAlias,
          color: Colors.transparent,
          elevation: material.elevation,
          shadowColor:
              material.shadowColor ??
              scheme.shadow.withValues(alpha: isDark ? .48 : .18),
          child: liquid
              ? LiquidGlass(
                  shape: baseShape,
                  dark: isDark,
                  blur: blurRadius ?? Pref.advancedMaterialBlur,
                  fallback: blurFilter,
                  child: foreground,
                )
              : BackdropFilter(
                  filter: blurFilter,
                  child: foreground,
                ),
        );
      },
    );
  }
}

class _AcrylicBlurCache {
  _AcrylicBlurCache(this.radius);

  final double radius;

  // Gaussian sigma in Flutter's logical coordinate space.
  late final overlay = ui.ImageFilter.blur(sigmaX: radius, sigmaY: radius);
  late final floating = ui.ImageFilter.blur(
    sigmaX: radius == 0 ? 0 : radius + 2,
    sigmaY: radius == 0 ? 0 : radius + 2,
  );
  static const List<double> _bandScales = [0.18, 0.36, 0.60, 0.88];

  late final _toolbar = List.generate(
    17,
    (step) {
      final sigma = step * radius * .55 / 16;
      return ui.ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: ui.TileMode.clamp,
      );
    },
    growable: false,
  );
  late final _progressive = [
    for (final scale in _bandScales)
      List.generate(
        17,
        (step) {
          final sigma = step * radius * scale / 16;
          return ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: ui.TileMode.clamp,
          );
        },
        growable: false,
      ),
  ];

  ui.ImageFilter toolbarAt(double progress) =>
      _toolbar[(progress.clamp(0.0, 1.0) * 16).round()];

  ui.ImageFilter progressiveAt(double progress, int band) =>
      _progressive[band.clamp(0, _bandScales.length - 1)][(progress.clamp(
                0.0,
                1.0,
              ) *
              16)
          .round()];
}

class _AcrylicFillPainter extends CustomPainter {
  _AcrylicFillPainter({
    required this.shape,
    required this.brightness,
  }) : super(repaint: AdvancedMaterials._noiseShader);

  final ShapeBorder shape;
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (rect.isEmpty) return;
    final isDark = brightness == Brightness.dark;
    final path = shape.getOuterPath(rect);
    canvas
      ..save()
      ..clipPath(path);

    // Subtle top luminosity sheen for Fluent acrylic depth.
    final sheenPaint = Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [
          Colors.white.withValues(
            alpha: isDark ? AdvancedMaterials._darkSheen : .24,
          ),
          Colors.white.withValues(alpha: .0),
        ],
      );
    canvas.drawRect(rect, sheenPaint);

    final noiseShader = AdvancedMaterials._noiseShader.value;
    if (noiseShader != null) {
      final noisePaint = Paint()
        ..shader = noiseShader
        ..color = Colors.white.withValues(
          alpha: isDark ? AdvancedMaterials._darkNoise : .022,
        );
      canvas.drawRect(rect, noisePaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_AcrylicFillPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.brightness != brightness;
}

class _AcrylicRimPainter extends CustomPainter {
  const _AcrylicRimPainter({
    required this.shape,
    required this.brightness,
    this.outlineColor,
  });

  final ShapeBorder shape;
  final Brightness brightness;
  final Color? outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (rect.width <= 1 || rect.height <= 1) return;
    final isDark = brightness == Brightness.dark;
    final rimPath = shape.getOuterPath(rect.deflate(0.45));
    final bottomColor = isDark
        ? Colors.white.withValues(alpha: .07)
        : (outlineColor ?? Colors.black).withValues(alpha: .10);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [
          Colors.white.withValues(alpha: isDark ? .26 : .72),
          bottomColor,
        ],
      );
    canvas.drawPath(rimPath, rimPaint);
  }

  @override
  bool shouldRepaint(_AcrylicRimPainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.brightness != brightness ||
      oldDelegate.outlineColor != outlineColor;
}
