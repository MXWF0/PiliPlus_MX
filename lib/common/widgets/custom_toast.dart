import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/mx/design/mx_notice_entrance.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';

class CustomToast extends StatelessWidget {
  const CustomToast(this.msg, {super.key});

  final String msg;

  static double toastOpacity = Pref.defaultToastOp;

  @override
  Widget build(BuildContext context) => MxNoticeEntrance(
    child: Semantics(liveRegion: true, child: _buildToast(context)),
  );

  Widget _buildToast(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomMargin = MediaQuery.viewPaddingOf(context).bottom + 30;
    const contentPadding = EdgeInsets.symmetric(horizontal: 17, vertical: 10);

    if (AdvancedMaterials.isEnabled(context)) {
      final isDark = colorScheme.brightness == Brightness.dark;
      const glassShape = StadiumBorder();
      final bg =
          Color.alphaBlend(
            colorScheme.primary.withValues(alpha: isDark ? .20 : .12),
            AdvancedMaterials.tint(colorScheme),
          ).withValues(
            alpha:
                AdvancedMaterials.resolveOpacity(
                  0.02,
                  brightness: colorScheme.brightness,
                ) *
                toastOpacity.clamp(.2, 1.0),
          );
      final text = Padding(
        padding: contentPadding,
        child: Text(
          msg,
          style: TextStyle(fontSize: 14, color: colorScheme.onSurface),
        ),
      );
      final liquid = AdvancedMaterials.liquidEnabled(context);
      final surface = Material(
        color: liquid
            ? bg.withValues(alpha: AdvancedMaterials.lensTint(bg.a))
            : bg,
        shape: glassShape,
        clipBehavior: Clip.antiAlias,
        child: liquid
            ? text
            : AdvancedMaterials.wrapAcrylicOverlay(
                shape: glassShape,
                brightness: colorScheme.brightness,
                outlineColor: colorScheme.onSurface,
                child: text,
              ),
      );
      return Padding(
        padding: EdgeInsets.only(bottom: bottomMargin),
        child: PhysicalShape(
          clipper: const ShapeBorderClipper(shape: glassShape),
          clipBehavior: Clip.antiAlias,
          color: Colors.transparent,
          elevation: 6,
          shadowColor: colorScheme.shadow.withValues(alpha: isDark ? .48 : .18),
          child: liquid
              ? AdvancedMaterials.capsule(context, surface)
              : BackdropFilter(
                  filter: AdvancedMaterials.overlayBlur,
                  child: surface,
                ),
        ),
      );
    }

    return Container(
      margin: EdgeInsets.only(bottom: bottomMargin),
      padding: contentPadding,
      decoration: ShapeDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: toastOpacity),
        shape: const StadiumBorder(),
      ),
      child: Text(
        msg,
        style: TextStyle(
          fontSize: 14,
          color: colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class LoadingWidget extends StatelessWidget {
  const LoadingWidget(this.msg, {super.key});

  ///loading msg
  final String msg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final onSurfaceVariant = colors.onSurfaceVariant;
    final isDark = colors.brightness == Brightness.dark;
    return SurfaceMaterial(
      kind: SurfaceMaterialKind.menu,
      material: Material(
        color: theme.dialogTheme.backgroundColor ?? colors.surface,
        shape: const G2ShapeBorder(radius: 18),
        elevation: 6,
        shadowColor: colors.shadow.withValues(alpha: isDark ? .45 : .18),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const .symmetric(horizontal: 30, vertical: 20),
          child: Column(
            spacing: 20,
            mainAxisSize: .min,
            children: [
              //loading animation
              CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation(onSurfaceVariant),
              ),
              //msg
              Text(msg, style: TextStyle(color: onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class NotifyWarning extends StatelessWidget {
  const NotifyWarning(this.msg, {super.key});

  final String msg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final onSurfaceVariant = colors.onSurfaceVariant;
    final isDark = colors.brightness == Brightness.dark;
    return MxNoticeEntrance(
      child: SurfaceMaterial(
        kind: SurfaceMaterialKind.menu,
        material: Material(
          color: theme.dialogTheme.backgroundColor ?? colors.surface,
          shape: const G2ShapeBorder(radius: 16),
          elevation: 6,
          shadowColor: colors.shadow.withValues(alpha: isDark ? .45 : .18),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const .symmetric(horizontal: 20, vertical: 10),
            child: Column(
              spacing: 5,
              mainAxisSize: .min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 22,
                  color: onSurfaceVariant,
                ),
                Text(msg, style: TextStyle(color: onSurfaceVariant)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
