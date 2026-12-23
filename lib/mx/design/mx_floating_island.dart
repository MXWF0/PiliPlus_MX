import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/motion/cover_motion.dart';
import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

Color _islandBackgroundColor(ColorScheme colors, bool glass) {
  if (!glass) {
    return colors.surfaceContainerHighest.withValues(alpha: 0.88);
  }
  final tint = AdvancedMaterials.tint(colors);
  if (colors.brightness == Brightness.dark) {
    return tint;
  }
  return Color.alphaBlend(Colors.white.withValues(alpha: 0.42), tint);
}

double _islandElevation(Brightness brightness, bool glass) {
  if (!glass) return 2;
  return brightness == Brightness.dark ? 6 : 4;
}

Color _islandShadowColor(ColorScheme colors, bool glass) {
  final isDark = colors.brightness == Brightness.dark;
  return colors.shadow.withValues(
    alpha: glass ? (isDark ? 0.38 : 0.10) : (isDark ? 0.42 : 0.14),
  );
}

class MxCircleIsland extends StatelessWidget {
  const MxCircleIsland({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.size = 40,
    this.badge,
    this.foregroundColor,
    this.haptic = true,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final Widget? badge;
  final Color? foregroundColor;
  final bool haptic;

  void _handleTap() {
    if (haptic) {
      HapticFeedback.selectionClick();
    }
    onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final glass = AdvancedMaterials.isEnabled(context);
    final fg = foregroundColor ?? colors.onSurface;
    final shape = glass
        ? const CircleBorder()
        : CircleBorder(
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.35),
              width: 0.8,
            ),
          );

    final material = Material(
      type: MaterialType.card,
      color: _islandBackgroundColor(colors, glass),
      elevation: _islandElevation(colors.brightness, glass),
      shadowColor: _islandShadowColor(colors, glass),
      surfaceTintColor: Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed == null ? null : _handleTap,
        child: Center(
          child: IconTheme(
            data: IconThemeData(size: 20, color: fg),
            child: icon,
          ),
        ),
      ),
    );

    Widget button = SizedBox.square(
      dimension: size,
      child: glass
          ? SurfaceMaterial(
              kind: SurfaceMaterialKind.floatingActionButton,
              material: material,
            )
          : material,
    );

    if (badge != null) {
      button = Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          badge!,
        ],
      );
    }

    final animated = MxPressMotion(
      enabled: onPressed != null,
      depth: .08,
      child: button,
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: animated);
    }
    return animated;
  }
}

class MxBackIsland extends StatelessWidget {
  const MxBackIsland({
    super.key,
    this.onPressed,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return MxCircleIsland(
      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
      tooltip: tooltip ?? MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}

class MxCapsuleIsland extends StatelessWidget {
  const MxCapsuleIsland({
    super.key,
    required this.children,
    this.height = 40,
    this.padding = const EdgeInsets.symmetric(horizontal: 4),
  });

  final List<Widget> children;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final island = MxIslandSurface(
      child: SizedBox(
        height: height,
        child: Padding(
          padding: padding,
          child: AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: children,
            ),
          ),
        ),
      ),
    );
    final route = ModalRoute.of(context);
    if (route is! PageRoute ||
        MediaQuery.disableAnimationsOf(context) ||
        (route.settings.name == '/' &&
            AdvancedMaterials.liquidEnabled(context))) {
      return island;
    }
    final entry = route.animation!;
    final cover = route.secondaryAnimation!;
    return AnimatedBuilder(
      animation: Listenable.merge([entry, cover]),
      child: island,
      builder: (context, child) {
        // Keep backdrop sampling live. No opacity layers or independent timers.
        final t = Curves.easeInOut.transform(entry.value.clamp(0.0, 1.0));
        final away = Curves.easeOut.transform(cover.value.clamp(0.0, 1.0));
        final lift = 1 - t;
        return Transform.translate(
          offset: Offset(0, -5 * lift - 3 * away),
          child: Transform.scale(
            alignment: AlignmentDirectional.centerEnd.resolve(
              Directionality.of(context),
            ),
            scale: 1 - .12 * lift - .08 * away + .025 * 4 * t * lift,
            child: child,
          ),
        );
      },
    );
  }
}

/// The floating island surface without a fixed height, for multiline controls.
class MxIslandSurface extends StatelessWidget {
  const MxIslandSurface({
    super.key,
    this.shape = const StadiumBorder(),
    required this.child,
  });

  final OutlinedBorder shape;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final glass = AdvancedMaterials.isEnabled(context);

    final surfaceMaterial = Material(
      type: MaterialType.card,
      color: _islandBackgroundColor(colors, glass),
      elevation: _islandElevation(colors.brightness, glass),
      shadowColor: _islandShadowColor(colors, glass),
      surfaceTintColor: Colors.transparent,
      shape: glass
          ? shape
          : shape.copyWith(
              side: BorderSide(
                color: colors.outlineVariant.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );

    if (glass) {
      return SurfaceMaterial(
        kind: SurfaceMaterialKind.floatingActionButton,
        material: surfaceMaterial,
      );
    }
    return surfaceMaterial;
  }
}

class MxIslandAction extends StatelessWidget {
  const MxIslandAction({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.foregroundColor,
    this.haptic = true,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? foregroundColor;
  final bool haptic;

  void _handleTap() {
    if (haptic) {
      HapticFeedback.selectionClick();
    }
    onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final fg = foregroundColor ?? ColorScheme.of(context).onSurface;
    final inner = SizedBox.square(
      dimension: 34,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed == null ? null : _handleTap,
        child: Center(
          child: IconTheme(
            data: IconThemeData(size: 19, color: fg),
            child: icon,
          ),
        ),
      ),
    );

    final animated = MxPressMotion(
      enabled: onPressed != null,
      depth: .11,
      child: inner,
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: animated);
    }
    return animated;
  }
}

/// Cover routes cross-fade whole pages. Hand off the trailing controls
/// separately so two live glass surfaces never draw on top of each other.
class MxCoverActions extends StatelessWidget {
  const MxCoverActions({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = context
        .dependOnInheritedWidgetOfExactType<CoverUnderlayProgress>();
    if (motion == null) return child;
    return AnimatedBuilder(
      animation: Listenable.merge([motion.opacity, motion.arrival]),
      child: child,
      builder: (context, actions) {
        final t = (motion.opacity.value * motion.arrival.value * 2 - 1).clamp(
          0.0,
          1.0,
        );
        final amount = Curves.easeOutCubic.transform(t);
        return Transform.scale(
          alignment: AlignmentDirectional.centerEnd.resolve(
            Directionality.of(context),
          ),
          scale: amount,
          child: actions,
        );
      },
    );
  }
}
