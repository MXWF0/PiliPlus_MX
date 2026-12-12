import 'package:PiliPlus/common/widgets/advanced_materials.dart';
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

class MxCircleIsland extends StatefulWidget {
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

  @override
  State<MxCircleIsland> createState() => _MxCircleIslandState();
}

class _MxCircleIslandState extends State<MxCircleIsland> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (widget.onPressed == null) return;
    if (widget.haptic) {
      HapticFeedback.selectionClick();
    }
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final glass = AdvancedMaterials.isEnabled(context);
    final fg = widget.foregroundColor ?? colors.onSurface;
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
        onTap: widget.onPressed == null ? null : _handleTap,
        onHighlightChanged: _setPressed,
        child: Center(
          child: IconTheme(
            data: IconThemeData(size: 20, color: fg),
            child: widget.icon,
          ),
        ),
      ),
    );

    Widget button = SizedBox.square(
      dimension: widget.size,
      child: glass
          ? SurfaceMaterial(
              kind: SurfaceMaterialKind.floatingActionButton,
              material: material,
            )
          : material,
    );

    if (widget.badge != null) {
      button = Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          widget.badge!,
        ],
      );
    }

    final animated = MediaQuery.disableAnimationsOf(context)
        ? button
        : AnimatedScale(
            scale: _pressed ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            child: button,
          );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: animated);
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
  Widget build(BuildContext context) => MxIslandSurface(
    child: SizedBox(
      height: height,
      child: Padding(
        padding: padding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: children,
        ),
      ),
    ),
  );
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

class MxIslandAction extends StatefulWidget {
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

  @override
  State<MxIslandAction> createState() => _MxIslandActionState();
}

class _MxIslandActionState extends State<MxIslandAction> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (widget.onPressed == null) return;
    if (widget.haptic) {
      HapticFeedback.selectionClick();
    }
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.foregroundColor ?? ColorScheme.of(context).onSurface;
    final inner = SizedBox.square(
      dimension: 34,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: widget.onPressed == null ? null : _handleTap,
        onHighlightChanged: _setPressed,
        child: Center(
          child: IconTheme(
            data: IconThemeData(size: 19, color: fg),
            child: widget.icon,
          ),
        ),
      ),
    );

    final animated = MediaQuery.disableAnimationsOf(context)
        ? inner
        : AnimatedScale(
            scale: _pressed ? 0.88 : 1.0,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOutCubic,
            child: inner,
          );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: animated);
    }
    return animated;
  }
}
