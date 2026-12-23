import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/motion/settle_curve.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';

const Curve _kExpandCurve = SettleCurve();

enum SearchOpening { immediate }

final class SearchExpansion {
  SearchExpansion({
    required this.source,
    required this.viewport,
    required this.color,
    required this.prompt,
    required this.icon,
    required this.iconColor,
    this.iconData = Icons.search_outlined,
    this.sourceBorder,
  });

  final RRect source;
  final Size viewport;
  final Color color;
  final ({InlineSpan span, Offset baseline, double width, TextScaler scaler})
  prompt;
  final Rect icon;
  final Color iconColor;
  final IconData iconData;
  final BorderSide? sourceBorder;

  final hintKey = GlobalKey();
  final fieldKey = GlobalKey();
  final submitIconKey = GlobalKey();

  static SearchExpansion? capture({
    required BuildContext context,
    required GlobalKey barKey,
    required GlobalKey? promptKey,
    required GlobalKey iconKey,
    required Color color,
    required Color iconColor,
    IconData iconData = Icons.search_outlined,
    double? radius,
    BorderSide? sourceBorder,
  }) {
    final overlay = Navigator.maybeOf(context)?.overlay?.context
        .findRenderObject();
    final bar = barKey.currentContext?.findRenderObject();
    final prompt = promptKey?.currentContext?.findRenderObject();
    final icon = iconKey.currentContext?.findRenderObject();
    if (overlay is! RenderBox ||
        !overlay.attached ||
        !overlay.hasSize ||
        bar is! RenderBox ||
        !bar.attached ||
        !bar.hasSize ||
        (promptKey != null &&
            (prompt is! RenderParagraph ||
                !prompt.attached ||
                !prompt.hasSize)) ||
        icon is! RenderBox ||
        !icon.attached ||
        !icon.hasSize) {
      return null;
    }
    final rect = MatrixUtils.transformRect(
      bar.getTransformTo(overlay),
      Offset.zero & bar.size,
    );
    if (!rect.isFinite ||
        rect.isEmpty ||
        rect.left < 0 ||
        rect.top < 0 ||
        rect.right > overlay.size.width ||
        rect.bottom > overlay.size.height) {
      return null;
    }
    final baseline = prompt is RenderParagraph
        ? prompt.getDryBaseline(prompt.constraints, TextBaseline.alphabetic)
        : null;
    if (promptKey != null && baseline == null) return null;
    return SearchExpansion(
      source: BorderRadius.circular(radius ?? rect.height / 2).toRRect(rect),
      viewport: overlay.size,
      color: color,
      icon: icon.localToGlobal(Offset.zero, ancestor: overlay) & icon.size,
      iconColor: iconColor,
      iconData: iconData,
      sourceBorder: sourceBorder,
      prompt: prompt is RenderParagraph && baseline != null
          ? (
              span: prompt.text,
              baseline: prompt.localToGlobal(
                Offset(0, baseline),
                ancestor: overlay,
              ),
              width: prompt.size.width,
              scaler: prompt.textScaler,
            )
          : (
              span: const TextSpan(text: ''),
              baseline: rect.center,
              width: 0,
              scaler: MediaQuery.textScalerOf(context),
            ),
    );
  }
}

class SearchExpansionTransitionsBuilder extends PageTransitionsBuilder {
  const SearchExpansionTransitionsBuilder({
    this.immediate = false,
    this.staged = false,
  });

  final bool immediate;
  final bool staged;
  static const contentHandoff = Interval(.68, .93, curve: Curves.easeOut);
  static const fieldHandoff = Interval(.86, .97, curve: Curves.easeInOut);
  static const iconHandoff = Interval(.88, .98, curve: Curves.easeOut);

  @override
  Duration get transitionDuration =>
      immediate ? Duration.zero : Duration(milliseconds: staged ? 280 : 210);

  @override
  Duration get reverseTransitionDuration =>
      immediate ? Duration.zero : Duration(milliseconds: staged ? 230 : 170);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (immediate || MediaQuery.disableAnimationsOf(context)) return child;
    // GetX also calls this builder for the route underneath the search page.
    if (route.settings.arguments is! SearchExpansion) {
      return AnimatedBuilder(
        animation: secondaryAnimation,
        child: child,
        builder: (context, child) {
          final t = secondaryAnimation.value;
          final progress = _kExpandCurve.transform(t);
          return Stack(
            fit: StackFit.expand,
            children: [
              child!,
              if (t > 0 && t < 1)
                IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.06 * progress),
                  ),
                ),
            ],
          );
        },
      );
    }
    final expansion = route.settings.arguments as SearchExpansion;
    final theme = Theme.of(context);
    final surface = theme.canvasColor;
    final brightness = theme.brightness;
    final viewport = route.navigator?.overlay?.context.findRenderObject();
    final direction = Directionality.of(context);
    // Keyboard insets shrink page content independently of the window size.
    if (viewport == null ||
        !viewport.attached ||
        MediaQuery.sizeOf(context) != expansion.viewport) {
      return FadeTransition(
        opacity: animation,
        child: ColoredBox(color: surface, child: child),
      );
    }
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        final progress = _kExpandCurve.transform(t);
        final clipper = _SearchPanelClipper(expansion.source, t, staged);
        return ClipRRect(
          clipper: clipper,
          child: ColoredBox(
            color: Color.lerp(expansion.color, surface, progress)!,
            child: IgnorePointer(
              ignoring: !animation.isCompleted,
              child: ExcludeSemantics(
                excluding: !animation.isCompleted,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    child!,
                    if (!animation.isCompleted)
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _SearchHeaderPainter(
                            expansion,
                            viewport,
                            direction,
                            brightness,
                            theme.colorScheme.onSurface,
                            theme.colorScheme.primary,
                            t,
                            progress,
                            clipper,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SearchHeaderPainter extends CustomPainter {
  const _SearchHeaderPainter(
    this.expansion,
    this.viewport,
    this.direction,
    this.brightness,
    this.inputColor,
    this.submitColor,
    this.time,
    this.progress,
    this.clipper,
  );

  final SearchExpansion expansion;
  final RenderObject viewport;
  final TextDirection direction;
  final Brightness brightness;
  final Color inputColor;
  final Color submitColor;
  final double time;
  final double progress;
  final _SearchPanelClipper clipper;

  @override
  void paint(Canvas canvas, Size size) {
    final border =
        expansion.sourceBorder ??
        BorderSide(
          color: brightness == Brightness.dark
              ? Colors.white.withValues(alpha: .18)
              : Colors.black.withValues(alpha: .14),
          width: .9,
        );
    final borderAlpha = border.color.a * (1 - progress);
    if (borderAlpha > 0.005) {
      final borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = border.width
        ..color = border.color.withValues(alpha: borderAlpha);
      canvas.drawRRect(
        clipper.getClip(size).deflate(border.width / 2),
        borderPaint,
      );
    }

    final source = expansion.prompt;
    final painterOpacity =
        1 -
        (clipper.staged
                ? SearchExpansionTransitionsBuilder.fieldHandoff
                : SearchExpansionTransitionsBuilder.contentHandoff)
            .transform(time);
    final iconOpacity = clipper.staged
        ? 1 - SearchExpansionTransitionsBuilder.iconHandoff.transform(time)
        : painterOpacity;
    if (painterOpacity <= 0.005 && iconOpacity <= 0.005) return;
    final hint = expansion.hintKey.currentContext?.findRenderObject();
    final original = source.span.toPlainText();
    var baseline = source.baseline;
    var width = source.width;

    void paintText(
      String textValue,
      TextStyle? style, {
      double opacity = 1.0,
      required double maxWidth,
    }) {
      final alpha = opacity * painterOpacity;
      if (textValue.isEmpty || alpha <= 0.005) return;
      final baseColor = style?.color ?? Colors.black;
      final effectiveStyle = (style ?? const TextStyle()).copyWith(
        color: baseColor.withValues(alpha: baseColor.a * alpha),
      );
      final tp = TextPainter(
        text: TextSpan(text: textValue, style: effectiveStyle),
        textDirection: direction,
        textScaler: source.scaler,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);
      tp.paint(
        canvas,
        baseline -
            Offset(
              0,
              tp.computeDistanceToActualBaseline(TextBaseline.alphabetic),
            ),
      );
      tp.dispose();
    }

    final hintBaseline =
        hint is RenderParagraph && hint.attached && hint.hasSize
        ? hint.getDryBaseline(hint.constraints, TextBaseline.alphabetic)
        : null;
    if (hint is RenderParagraph && hintBaseline != null && viewport.attached) {
      final textProgress = clipper.staged
          ? const Interval(0, .79, curve: _kExpandCurve).transform(time)
          : progress;
      final targetBaseline = hint.localToGlobal(
        Offset(
          0,
          hintBaseline,
        ),
        ancestor: viewport,
      );
      baseline = Offset.lerp(baseline, targetBaseline, textProgress)!;
      width += (hint.size.width - width) * textProgress;
      final field = expansion.fieldKey.currentWidget;
      final input = field is TextField ? field.controller?.text ?? '' : '';
      final destination = input.isEmpty ? hint.text.toPlainText() : input;
      final changed = original != destination;
      final targetStyle = input.isNotEmpty && hint.text.style != null
          ? hint.text.style!.copyWith(
              color: inputColor,
            )
          : hint.text.style;
      final style = TextStyle.lerp(
        source.span.style,
        targetStyle,
        textProgress,
      );

      if (!changed) {
        paintText(original, style, maxWidth: width);
      } else {
        if (original.isNotEmpty && time < 0.56) {
          final fadeOut =
              1.0 -
              const Interval(
                0.10,
                0.56,
                curve: Curves.easeInOut,
              ).transform(time);
          paintText(original, style, opacity: fadeOut, maxWidth: width);
        }
        final fadeInStart = original.isEmpty ? 0.04 : 0.28;
        final fadeInEnd = original.isEmpty ? 0.46 : 0.82;
        if (time > fadeInStart) {
          final fadeIn = Interval(
            fadeInStart,
            fadeInEnd,
            curve: Curves.easeOutCubic,
          ).transform(time);
          paintText(destination, style, opacity: fadeIn, maxWidth: width);
        }
      }
    } else {
      paintText(original, source.span.style, maxWidth: width);
    }

    void paintGlyph(
      IconData glyph,
      Rect rect,
      Color color,
      double opacity, {
      double scale = 1.0,
    }) {
      if (opacity <= 0.005) return;
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(glyph.codePoint),
          style: TextStyle(
            fontFamily: glyph.fontFamily,
            package: glyph.fontPackage,
            fontSize: rect.width * scale,
            color: color.withValues(alpha: color.a * opacity),
            height: 1,
          ),
        ),
        textDirection: direction,
      )..layout();
      tp.paint(canvas, rect.center - tp.size.center(Offset.zero));
      tp.dispose();
    }

    final targetIcon = expansion.submitIconKey.currentContext
        ?.findRenderObject();
    final iconBox =
        targetIcon is RenderBox &&
            targetIcon.attached &&
            targetIcon.hasSize &&
            viewport.attached
        ? targetIcon
        : null;
    if (clipper.staged && iconBox != null) {
      final travel = const Interval(
        .23,
        .88,
        curve: _kExpandCurve,
      ).transform(time);
      var icon = Rect.lerp(
        expansion.icon,
        iconBox.localToGlobal(Offset.zero, ancestor: viewport) & iconBox.size,
        travel,
      )!;
      final room = math.max(
        0.0,
        clipper.getClip(size).bottom - icon.bottom - 3,
      );
      icon = icon.shift(
        Offset(0, math.min(room, 6 * math.sin(math.pi * travel))),
      );
      final color = Color.lerp(
        expansion.iconColor,
        submitColor,
        travel,
      )!;
      final glyphMix = const Interval(.50, .76).transform(time);
      paintGlyph(
        expansion.iconData,
        icon,
        color,
        (1 - glyphMix) * iconOpacity,
      );
      paintGlyph(Icons.search, icon, color, glyphMix * iconOpacity);
      return;
    }

    final srcFade =
        1.0 - const Interval(0.0, 0.38, curve: Curves.easeOut).transform(time);
    paintGlyph(
      expansion.iconData,
      expansion.icon,
      expansion.iconColor,
      srcFade,
      scale: ui.lerpDouble(1.0, 0.85, 1.0 - srcFade)!,
    );
    if (iconBox != null) {
      final dstFade = const Interval(
        0.42,
        0.88,
        curve: Curves.easeOut,
      ).transform(time);
      final targetRect =
          iconBox.localToGlobal(Offset.zero, ancestor: viewport) & iconBox.size;
      paintGlyph(
        Icons.search,
        targetRect,
        submitColor,
        dstFade * painterOpacity,
        scale: ui.lerpDouble(0.85, 1.0, dstFade)!,
      );
    }
  }

  @override
  bool shouldRepaint(_SearchHeaderPainter oldDelegate) =>
      time != oldDelegate.time ||
      expansion != oldDelegate.expansion ||
      viewport != oldDelegate.viewport ||
      direction != oldDelegate.direction ||
      brightness != oldDelegate.brightness ||
      inputColor != oldDelegate.inputColor ||
      submitColor != oldDelegate.submitColor ||
      clipper.staged != oldDelegate.clipper.staged;
}

class _SearchPanelClipper extends CustomClipper<RRect> {
  const _SearchPanelClipper(this.source, this.time, this.staged);

  final RRect source;
  final double time;
  final bool staged;

  @override
  RRect getClip(Size size) {
    if (time == 0) return source;
    final p = _kExpandCurve.transform(time);
    const ease = _kExpandCurve;
    // Settle the horizontal bounds before extending the full page vertically.
    final center = staged
        ? const Interval(0, .24, curve: ease).transform(time)
        : 0.0;
    final width = staged
        ? const Interval(.08, .59, curve: ease).transform(time)
        : p;
    final top = staged
        ? const Interval(.24, 1, curve: ease).transform(time)
        : p;
    final bottom = staged
        ? const Interval(.17, 1, curve: ease).transform(time)
        : p;
    final radiusFactor =
        1 -
        (staged
            ? ease.transform(time)
            : const Interval(
                .18,
                1,
                curve: Curves.easeInCubic,
              ).transform(time));
    final rightInset = size.width - source.right;
    final centeredInset = math.min(source.left, rightInset);
    final rect = Rect.fromLTRB(
      ui.lerpDouble(source.left, centeredInset, center)! * (1 - width),
      source.top * (1 - top),
      size.width -
          ui.lerpDouble(rightInset, centeredInset, center)! * (1 - width),
      ui.lerpDouble(source.bottom, size.height, bottom)!,
    );
    return RRect.fromRectAndCorners(
      rect,
      topLeft: source.tlRadius * radiusFactor,
      topRight: source.trRadius * radiusFactor,
      bottomLeft: source.blRadius * radiusFactor,
      bottomRight: source.brRadius * radiusFactor,
    );
  }

  @override
  bool shouldReclip(_SearchPanelClipper oldClipper) =>
      source != oldClipper.source ||
      time != oldClipper.time ||
      staged != oldClipper.staged;
}
