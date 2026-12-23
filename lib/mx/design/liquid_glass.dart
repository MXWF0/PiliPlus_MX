import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One immutable program, independent uniforms for each visible lens.
class LiquidGlass extends StatefulWidget {
  const LiquidGlass({
    super.key,
    required this.shape,
    required this.dark,
    required this.blur,
    required this.fallback,
    required this.child,
  });
  final ShapeBorder shape;
  final bool dark;
  final double blur;
  final ui.ImageFilter fallback;
  final Widget child;

  static ui.FragmentProgram? _loaded;
  static final _program = ui.FragmentProgram.fromAsset(
    'shaders/liquid_glass.frag',
  ).then((program) => _loaded = program);

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 230),
  );
  Offset _contact = const Offset(.5, .5);
  int? _pointer;
  late final _pending = LiquidGlass._loaded == null
      ? LiquidGlass._program
      : null;

  void _release(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _press.reverse();
  }

  void _track(PointerEvent event) {
    if (event.pointer != _pointer) return;
    final size = context.size!;
    final next = Offset(
      (event.localPosition.dx / size.width).clamp(0.0, 1.0),
      (event.localPosition.dy / size.height).clamp(0.0, 1.0),
    );
    if ((next - _contact).distanceSquared > .0001) {
      setState(() => _contact = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    // New surfaces should never spend their first frame showing acrylic
    // just because a completed Future delivers asynchronously.
    return FutureBuilder(
      initialData: LiquidGlass._loaded,
      future: _pending,
      builder: (context, result) {
        if (result.hasError) {
          debugPrint('Liquid glass unavailable: ${result.error}');
        }
        return _buildLens(result.data, reduce);
      },
    );
  }

  Widget _buildLens(ui.FragmentProgram? program, bool reduce) => Listener(
    onPointerDown: (event) {
      if (reduce || _pointer != null) return;
      _pointer = event.pointer;
      _track(event);
      _press.forward();
    },
    onPointerMove: _track,
    onPointerCancel: _release,
    onPointerUp: _release,
    child: AnimatedBuilder(
      animation: _press,
      child: widget.child,
      builder: (context, child) => _Lens(
        program,
        widget.fallback,
        (
          shape: widget.shape,
          dark: widget.dark,
          blur: widget.blur,
          dpr: View.of(context).devicePixelRatio,
          lift: Curves.easeOut.transform(_press.value),
          contact: _contact,
        ),
        child: child!,
      ),
    ),
  );

  @override
  void dispose() {
    _pointer = null;
    _press.dispose();
    super.dispose();
  }
}

typedef _Optics = ({
  ShapeBorder shape,
  bool dark,
  double blur,
  double dpr,
  Offset contact,
  double lift,
});

class _Lens extends SingleChildRenderObjectWidget {
  const _Lens(this.program, this.fallback, this.optics, {required super.child});
  final ui.FragmentProgram? program;
  final ui.ImageFilter fallback;
  final _Optics optics;
  @override
  _RenderLens createRenderObject(BuildContext context) =>
      _RenderLens(program?.fragmentShader(), fallback, optics);
  @override
  void updateRenderObject(BuildContext context, _RenderLens renderObject) {
    if (renderObject.effect == null && program != null) {
      renderObject
        ..effect = program!.fragmentShader()
        ..markNeedsPaint();
    }
    renderObject
      ..fallback = fallback
      ..optics = optics;
  }
}

class _RenderLens extends RenderProxyBox {
  _RenderLens(this.effect, this.fallback, this._optics);
  ui.FragmentShader? effect;
  ui.ImageFilter fallback;
  _Optics _optics;
  set optics(_Optics next) {
    if (next == _optics) return;
    _optics = next;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty || child == null) {
      layer = null;
      return;
    }
    final backdrop = (layer ??= _LensLayer(this)) as _LensLayer;
    context.pushLayer(backdrop, super.paint, offset);
  }

  ui.ImageFilter filterFor(Rect rect) {
    final shader = effect;
    if (shader == null) return fallback;
    final o = _optics;
    final scale = o.dpr * rect.width / size.width;
    final (top, bottom) = switch (o.shape) {
      G2ShapeBorder(:final radius, :final topOnly) => (
        radius,
        topOnly ? 0.0 : radius,
      ),
      RoundedRectangleBorder(:final borderRadius) ||
      RoundedSuperellipseBorder(:final borderRadius) => (
        borderRadius.resolve(TextDirection.ltr).topLeft.x,
        borderRadius.resolve(TextDirection.ltr).bottomLeft.x,
      ),
      _ => (size.shortestSide / 2, size.shortestSide / 2),
    };
    // Fuse small control diffusion into the refraction pass. Large panels
    // need a wider Gaussian to separate text from the content underneath.
    final compact = size.shortestSide <= 72;
    shader
      ..setFloat(2, rect.left * o.dpr)
      ..setFloat(3, rect.top * o.dpr)
      ..setFloat(4, rect.width * o.dpr)
      ..setFloat(5, rect.height * o.dpr)
      ..setFloat(6, top * scale)
      ..setFloat(7, bottom * scale)
      ..setFloat(8, scale)
      ..setFloat(9, o.dark ? 1 : 0)
      ..setFloat(10, o.lift)
      ..setFloat(11, o.contact.dx)
      ..setFloat(12, o.contact.dy)
      ..setFloat(13, compact ? o.blur * scale * .15 : 0)
      ..setFloat(14, o.shape is G2ShapeBorder ? 1 : 0);
    final lens = ui.ImageFilter.shader(
      shader,
      filterQuality: ui.FilterQuality.low,
    );
    // Diffuse the source before bending rays, never blur the rim or labels.
    final panel = ((size.shortestSide - 64) / 96).clamp(0.0, 1.0);
    final sigma = o.blur * (.22 + .18 * panel);
    return compact || sigma == 0
        ? lens
        : ui.ImageFilter.compose(
            outer: lens,
            inner: ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: ui.TileMode.clamp,
            ),
          );
  }

  @override
  void dispose() {
    effect?.dispose();
    super.dispose();
  }
}

// A scroll or route transform can move a retained child without painting it.
// Resolve screen-space coordinates after ancestor transforms have settled.
class _LensLayer extends BackdropFilterLayer {
  _LensLayer(this.lens);
  final _RenderLens lens;
  (Rect, _Optics, ui.FragmentShader?, ui.ImageFilter)? _last;

  @override
  void updateSubtreeNeedsAddToScene() {
    final rect = MatrixUtils.transformRect(
      lens.getTransformTo(null),
      Offset.zero & lens.size,
    );
    final next = (rect, lens._optics, lens.effect, lens.fallback);
    if (next != _last) {
      _last = next;
      filter = lens.filterFor(rect);
      // Uniforms can change without changing the shader identity.
      markNeedsAddToScene();
    }
    super.updateSubtreeNeedsAddToScene();
  }
}
