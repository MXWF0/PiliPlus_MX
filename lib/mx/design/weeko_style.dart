import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

abstract final class WeekoStyle {
  static AnimationStyle sheetMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 310),
          reverseDuration: Duration(milliseconds: 210),
          curve: Cubic(.19, .78, .22, 1),
          reverseCurve: Cubic(.25, .68, .32, 1),
        );

  static AnimationStyle dialogMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 215),
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeOut,
        );

  static const double controlRadius = 12;
  static const double smallCardRadius = 16;
  static const double cardRadius = 22;
  static const double dialogRadius = 24;
  static const double sheetRadius = 32;
  static const double pageInset = 16;
  static const double sectionSpacing = 20;
  static const double rowInset = 20;
  static const double minActionHeight = 48;
  static const double cardTint = .06;
  static const double actionTint = .10;
  static const double chipTint = .075;

  static const rowPadding = EdgeInsets.symmetric(horizontal: rowInset);
  static const dialogShape = G2ShapeBorder(radius: dialogRadius);
  static const sheetShape = G2ShapeBorder(radius: sheetRadius, topOnly: true);

  static const Color darkOverlayColor = AdvancedMaterials.playerMenuColor;
  static const ShapeBorder darkOverlayShape = G2ShapeBorder(
    radius: smallCardRadius,
  );

  static Color darkOverlayAccent(BuildContext context) {
    final colors = ColorScheme.of(context);
    return colors.brightness == .dark ? colors.primary : colors.inversePrimary;
  }

  static Color tonal(Color base, Color accent, double amount) =>
      Color.alphaBlend(accent.withValues(alpha: amount), base);

  static Color accentFill(ColorScheme colors, [double amount = actionTint]) =>
      colors.primary.withValues(alpha: amount);

  static bool inGlassSurface(BuildContext context) =>
      _WeekoGlassScope.of(context) &&
      Theme.of(context).extension<SurfaceMaterialTheme>()?.enabled == true;

  static Color cardColor(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (inGlassSurface(context)) {
      return Colors.white.withValues(
        alpha: AdvancedMaterials.innerCardOpacity(colors.brightness),
      );
    }
    final surface = colors.brightness == .dark && colors.surface == Colors.black
        ? theme.cardTheme.color ??
              tonal(colors.surface, colors.surfaceContainerLow, .6)
        : colors.surfaceContainerLow;
    return theme.extension<SurfaceMaterialTheme>()?.enabled == true
        ? tonal(surface, colors.primary, cardTint)
        : surface;
  }

  static TextStyle sectionTitle(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge!.copyWith(
        fontSize: 14,
        color: ColorScheme.of(context).onSurfaceVariant,
      );

  static ButtonStyle actionStyle(
    BuildContext context, {
    bool filled = false,
    bool destructive = false,
  }) {
    final colors = ColorScheme.of(context);
    final color = destructive ? colors.error : colors.primary;
    return TextButton.styleFrom(
      foregroundColor: color,
      backgroundColor: filled
          ? color.withValues(alpha: destructive ? .12 : actionTint)
          : Colors.transparent,
      minimumSize: const Size(0, minActionHeight),
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: const G2ShapeBorder(radius: controlRadius),
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    );
  }

  static InputDecoration field(
    BuildContext context,
    String label, {
    Widget? suffixIcon,
  }) {
    final color = ColorScheme.of(context);
    const shape = G2ShapeBorder(radius: controlRadius);
    return InputDecoration(
      labelText: label,
      suffixIcon: suffixIcon,
      border: const ShapedInputBorder(shape: shape),
      enabledBorder: ShapedInputBorder(
        shape: shape,
        borderSide: BorderSide(
          color: color.onSurfaceVariant.withValues(alpha: .15),
        ),
      ),
      focusedBorder: ShapedInputBorder(
        shape: shape,
        borderSide: BorderSide(
          color: tonal(color.surface, color.primary, .76),
          width: 1.5,
        ),
      ),
    );
  }
}

class _WeekoGlassScope extends InheritedWidget {
  const _WeekoGlassScope({required this.enabled, required super.child});

  final bool enabled;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_WeekoGlassScope>()?.enabled ==
      true;

  @override
  bool updateShouldNotify(_WeekoGlassScope oldWidget) =>
      oldWidget.enabled != enabled;
}

class WeekoCard extends StatelessWidget {
  const WeekoCard({
    super.key,
    required this.child,
    this.radius = WeekoStyle.cardRadius,
  });

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final inGlass = WeekoStyle.inGlassSurface(context);
    final isDark = Theme.of(context).colorScheme.brightness == .dark;
    return Material(
      color: WeekoStyle.cardColor(context),
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      clipBehavior: .antiAlias,
      shape: G2ShapeBorder(
        radius: radius,
        side: inGlass
            ? BorderSide(
                color: Colors.white.withValues(alpha: isDark ? .11 : .68),
                width: 0.7,
              )
            : BorderSide.none,
      ),
      child: child,
    );
  }
}

class WeekoSection extends StatelessWidget {
  const WeekoSection({
    super.key,
    required this.title,
    this.trailing,
    required this.child,
  });

  final String title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.only(
          start: 12,
          end: 12,
          bottom: 8,
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: WeekoStyle.sectionTitle(context)),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
      WeekoCard(
        child: ListTileTheme.merge(
          contentPadding: WeekoStyle.rowPadding,
          subtitleTextStyle: Theme.of(context).textTheme.bodySmall!.copyWith(
            color: ColorScheme.of(context).onSurfaceVariant,
          ),
          child: child,
        ),
      ),
    ],
  );
}

class WeekoInlineBadge extends StatelessWidget {
  const WeekoInlineBadge(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = ColorScheme.of(context).primary;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: accent.withValues(alpha: WeekoStyle.actionTint),
        shape: const G2ShapeBorder(radius: 6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall!
              .copyWith(color: accent),
        ),
      ),
    );
  }
}

/// Passes presentation to the original controls without rebuilding their models
/// or replacing their callbacks.
class WeekoRowStyle extends InheritedWidget {
  const WeekoRowStyle({
    super.key,
    this.titleBadge,
    this.showLeading = true,
    required super.child,
  });

  final Widget? titleBadge;
  final bool showLeading;

  static WeekoRowStyle? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WeekoRowStyle>();

  Widget title(Widget title) => titleBadge == null
      ? title
      : Row(
          mainAxisSize: .min,
          spacing: 6,
          children: [
            Flexible(child: title),
            titleBadge!,
          ],
        );

  @override
  bool updateShouldNotify(WeekoRowStyle oldWidget) =>
      oldWidget.titleBadge != titleBadge ||
      oldWidget.showLeading != showLeading;
}

class WeekoActionRow extends StatelessWidget {
  const WeekoActionRow({
    super.key,
    required this.onCancel,
    this.onConfirm,
    this.cancelLabel = '取消',
    this.confirmLabel = '确定',
    this.confirmChild,
    this.destructive = false,
  });

  final VoidCallback onCancel;
  final VoidCallback? onConfirm;
  final String cancelLabel;
  final String confirmLabel;
  final Widget? confirmChild;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final cancel = TextButton(
      onPressed: onCancel,
      style: WeekoStyle.actionStyle(context),
      child: Text(cancelLabel),
    );
    return Row(
      spacing: 8,
      children: [
        Expanded(child: MxPressMotion(depth: .035, child: cancel)),
        Expanded(
          child: onConfirm == null && confirmChild == null
              ? const SizedBox.shrink()
              : MxPressMotion(
                  enabled: onConfirm != null,
                  depth: .035,
                  child: TextButton(
                    onPressed: onConfirm,
                    style: WeekoStyle.actionStyle(
                      context,
                      filled: true,
                      destructive: destructive,
                    ),
                    child: confirmChild ?? Text(confirmLabel),
                  ),
                ),
        ),
      ],
    );
  }
}

class WeekoDialog extends StatelessWidget {
  const WeekoDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.contentPadding,
    this.constraints,
  });

  final Widget? title;
  final Widget? content;
  final WeekoActionRow? actions;
  final EdgeInsetsGeometry? contentPadding;
  final BoxConstraints? constraints;

  @override
  Widget build(BuildContext context) {
    final dialog = _dialog(context);
    final route = ModalRoute.of(context);
    if (route is! DialogRoute || MediaQuery.disableAnimationsOf(context)) {
      return dialog;
    }
    // Use the route's own clock so a back press during entrance retraces
    // the same pose, with no independent timer left behind after dismissal.
    return ScaleTransition(
      scale: route.animation!.drive(
        Tween<double>(begin: .925, end: 1).chain(
          CurveTween(curve: const Cubic(.16, .8, .34, 1.23)),
        ),
      ),
      child: dialog,
    );
  }

  Widget _dialog(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final glass = theme.extension<SurfaceMaterialTheme>()?.enabled == true;
    final body = content == null
        ? null
        : (glass ? _WeekoGlassScope(enabled: true, child: content!) : content);
    final shadow = glass
        ? colors.shadow.withValues(
            alpha: colors.brightness == .dark ? .45 : .16,
          )
        : Colors.transparent;
    if (title == null && actions == null && body != null) {
      return Dialog(
        constraints: constraints,
        shape: WeekoStyle.dialogShape,
        clipBehavior: Clip.antiAlias,
        elevation: glass ? 6 : 0,
        shadowColor: shadow,
        surfaceTintColor: Colors.transparent,
        child: Padding(padding: contentPadding ?? EdgeInsets.zero, child: body),
      );
    }
    return AlertDialog(
      title: title,
      content: body,
      contentPadding: contentPadding,
      constraints: constraints,
      shape: WeekoStyle.dialogShape,
      clipBehavior: .antiAlias,
      elevation: glass ? 6 : 0,
      shadowColor: shadow,
      surfaceTintColor: Colors.transparent,
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      actions: [?actions],
    );
  }
}

class WeekoSheetHandle extends StatelessWidget {
  const WeekoSheetHandle({super.key});

  static const double height = 16;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: ColorScheme.of(context).onSurfaceVariant
              .withValues(alpha: .24),
          shape: const StadiumBorder(),
        ),
        child: const SizedBox(width: 36, height: 4),
      ),
    ),
  );
}

class WeekoSheetSurface extends StatelessWidget {
  const WeekoSheetSurface({
    super.key,
    required this.child,
    this.showHandle,
    this.margin,
    this.expand = true,
    this.isolateContentRepaint = false,
  });

  final Widget child;
  final bool? showHandle;
  final EdgeInsetsGeometry? margin;
  final bool expand;
  final bool isolateContentRepaint;

  static Widget material(
    BuildContext context, {
    required Widget child,
    ShapeBorder? shape,
    Color? color,
  }) {
    final theme = Theme.of(context);
    final glass = theme.extension<SurfaceMaterialTheme>()?.enabled == true;
    return SurfaceMaterial(
      kind: SurfaceMaterialKind.bottomSheet,
      material: Material(
        color: color ?? theme.colorScheme.surface,
        shape:
            shape ??
            (MediaQuery.isPortraitOf(context)
                ? WeekoStyle.sheetShape
                : WeekoStyle.dialogShape),
        clipBehavior: Clip.antiAlias,
        child: glass ? _WeekoGlassScope(enabled: true, child: child) : child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPortrait = MediaQuery.isPortraitOf(context);
    final handle = showHandle ?? isPortrait;
    final body = SafeArea(
      top: false,
      left: false,
      right: false,
      child: isolateContentRepaint ? RepaintBoundary(child: child) : child,
    );
    final content = Column(
      mainAxisSize: expand ? .max : .min,
      crossAxisAlignment: .stretch,
      children: [
        if (handle) const WeekoSheetHandle(),
        if (expand) Expanded(child: body) else Flexible(child: body),
      ],
    );
    final surface = material(context, child: content);
    if (isPortrait) return surface;
    return Padding(
      padding: margin ?? const EdgeInsets.all(12),
      child: surface,
    );
  }
}

class WeekoActionItem {
  const WeekoActionItem({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.destructive = false,
    this.enabled = true,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool destructive;
  final bool enabled;
  final VoidCallback onTap;
}

class WeekoActionGroup {
  const WeekoActionGroup({this.title, required this.items});

  final String? title;
  final List<WeekoActionItem> items;
}

Future<T?> showWeekoActionSheet<T>(
  BuildContext context, {
  String? title,
  required List<WeekoActionGroup> groups,
  double maxWidth = 640,
}) {
  final validGroups = [
    for (final group in groups)
      if (group.items.isNotEmpty) group,
  ];
  return showModalBottomSheet<T>(
    context: context,
    sheetAnimationStyle: WeekoStyle.sheetMotion(context),
    backgroundColor: Colors.transparent,
    elevation: 0,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxWidth: maxWidth,
      maxHeight: MediaQuery.sizeOf(context).height * .85,
    ),
    builder: (sheetContext) {
      final colors = ColorScheme.of(sheetContext);
      final theme = Theme.of(sheetContext);
      Widget buildGroup(WeekoActionGroup group) {
        final rows = Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            for (final item in group.items)
              ListTile(
                enabled: item.enabled,
                minTileHeight: WeekoStyle.minActionHeight,
                contentPadding: WeekoStyle.rowPadding,
                leading: item.leading == null
                    ? null
                    : IconTheme(
                        data: IconThemeData(
                          size: 20,
                          color: item.destructive
                              ? colors.error
                              : colors.onSurfaceVariant,
                        ),
                        child: item.leading!,
                      ),
                title: Text(
                  item.title,
                  style: item.destructive
                      ? TextStyle(color: colors.error)
                      : null,
                ),
                subtitle: item.subtitle == null ? null : Text(item.subtitle!),
                trailing: item.trailing,
                onTap: item.enabled
                    ? () {
                        Navigator.of(sheetContext).pop();
                        item.onTap();
                      }
                    : null,
              ),
          ],
        );
        return group.title == null
            ? WeekoCard(child: rows)
            : WeekoSection(title: group.title!, child: rows);
      }

      return WeekoSheetSurface(
        expand: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            WeekoStyle.pageInset,
            0,
            WeekoStyle.pageInset,
            WeekoStyle.pageInset,
          ),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 8,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
                  child: Semantics(
                    header: true,
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                ),
              for (final group in validGroups) buildGroup(group),
            ],
          ),
        ),
      );
    },
  );
}

class WeekoSheetHeader extends StatelessWidget {
  const WeekoSheetHeader({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
    this.onTitleTap,
    this.infoIcon = false,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTitleTap;
  final bool infoIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget heading = Row(
      mainAxisSize: .min,
      spacing: 6,
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall!.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (infoIcon)
          Icon(
            Icons.info_outline,
            size: 15,
            color: colors.onSurfaceVariant,
          ),
      ],
    );
    if (onTitleTap != null) {
      heading = InkWell(
        onTap: onTitleTap,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: heading,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: WeekoStyle.pageInset),
      child: SizedBox(
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (leading != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: leading,
              ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: leading != null || trailing != null ? 56 : 0,
              ),
              child: Semantics(header: true, child: heading),
            ),
            if (trailing != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: trailing,
              ),
          ],
        ),
      ),
    );
  }
}

class WeekoSliderTile extends StatelessWidget {
  const WeekoSliderTile({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    this.sliderLabel,
    required this.onChanged,
    this.onChangeEnd,
    this.onReset,
    this.resetTooltip,
    this.inputScale = 1,
    this.inputOffset = 0,
    this.inputDecimals = 0,
    this.inputSuffix = '',
    this.allowManualInput = true,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String? sliderLabel;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final VoidCallback? onReset;
  final String? resetTooltip;
  final double inputScale;
  final double inputOffset;
  final int inputDecimals;
  final String inputSuffix;
  final bool allowManualInput;

  String _formatDisplay(double raw) {
    final display = raw * inputScale + inputOffset;
    return inputDecimals <= 0
        ? display.round().toString()
        : display.toStringAsFixed(inputDecimals);
  }

  Future<void> _openManualInput(BuildContext context) async {
    final clamped = value.clamp(min, max).toDouble();
    final minDisplay = min * inputScale + inputOffset;
    final maxDisplay = max * inputScale + inputOffset;
    final result = await showDialog<double>(
      context: context,
      animationStyle: WeekoStyle.dialogMotion(context),
      builder: (dialogContext) => _WeekoNumberInputDialog(
        title: label,
        initialText: _formatDisplay(clamped),
        minDisplay: minDisplay,
        maxDisplay: maxDisplay,
        minText: _formatDisplay(min),
        maxText: _formatDisplay(max),
        decimals: inputDecimals,
        suffix: inputSuffix,
      ),
    );
    if (!context.mounted || result == null) return;
    final raw = ((result - inputOffset) / inputScale)
        .clamp(min, max)
        .toDouble();
    onChanged?.call(raw);
    onChangeEnd?.call(raw);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sliderTheme = SliderThemeData(
      trackHeight: 4,
      thumbColor: colors.primary,
      activeTrackColor: colors.primary,
      inactiveTrackColor: colors.onSurfaceVariant.withValues(alpha: .16),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
    );
    final valueStyle = theme.textTheme.labelMedium!.copyWith(
      color: colors.primary,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        WeekoStyle.rowInset,
        10,
        12,
        6,
      ),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            spacing: 6,
            children: [
              Expanded(
                child: Text(label, style: theme.textTheme.bodyMedium),
              ),
              if (allowManualInput && onChanged != null)
                Tooltip(
                  message: '点击手动输入',
                  child: Material(
                    color: WeekoStyle.accentFill(colors, WeekoStyle.chipTint),
                    shape: const G2ShapeBorder(radius: 8),
                    clipBehavior: .antiAlias,
                    child: InkWell(
                      onTap: () => _openManualInput(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: Text(valueText, style: valueStyle),
                      ),
                    ),
                  ),
                )
              else
                Text(valueText, style: valueStyle),
              if (onReset != null)
                IconButton(
                  tooltip: resetTooltip,
                  onPressed: onReset,
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                ),
            ],
          ),
          SliderTheme(
            data: sliderTheme,
            child: Slider(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              min: min,
              max: max,
              divisions: divisions,
              value: value.clamp(min, max),
              label: sliderLabel,
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekoNumberInputDialog extends StatefulWidget {
  const _WeekoNumberInputDialog({
    required this.title,
    required this.initialText,
    required this.minDisplay,
    required this.maxDisplay,
    required this.minText,
    required this.maxText,
    required this.decimals,
    required this.suffix,
  });

  final String title;
  final String initialText;
  final double minDisplay;
  final double maxDisplay;
  final String minText;
  final String maxText;
  final int decimals;
  final String suffix;

  @override
  State<_WeekoNumberInputDialog> createState() =>
      _WeekoNumberInputDialogState();
}

class _WeekoNumberInputDialogState extends State<_WeekoNumberInputDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.initialText.length,
      );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_controller.text.trim());
    if (parsed == null) {
      setState(() => _errorText = '请输入有效数字');
      return;
    }
    if (parsed < widget.minDisplay - 1e-6 ||
        parsed > widget.maxDisplay + 1e-6) {
      setState(
        () => _errorText = '请输入 ${widget.minText} ~ ${widget.maxText} 之间的数值',
      );
      return;
    }
    Navigator.of(
      context,
    ).pop(parsed.clamp(widget.minDisplay, widget.maxDisplay).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final allowDecimal = widget.decimals > 0;
    final allowNegative = widget.minDisplay < 0;
    final pattern = switch ((allowDecimal, allowNegative)) {
      (true, true) => r'[0-9.\-]',
      (true, false) => r'[0-9.]',
      (false, true) => r'[0-9\-]',
      (false, false) => r'[0-9]',
    };
    return WeekoDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 6),
        child: TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.numberWithOptions(
            decimal: allowDecimal,
            signed: allowNegative,
          ),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(pattern)),
          ],
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          onSubmitted: (_) => _submit(),
          decoration: WeekoStyle.field(context, '输入数值').copyWith(
            suffixText: widget.suffix.isEmpty ? null : widget.suffix,
            helperText:
                '范围：${widget.minText} ~ ${widget.maxText}${widget.suffix}',
            errorText: _errorText,
          ),
        ),
      ),
      actions: WeekoActionRow(
        onCancel: () => Navigator.of(context).pop(),
        onConfirm: _submit,
      ),
    );
  }
}

PopupMenuItem<T> weekoDarkPopupItem<T>(
  BuildContext context, {
  required T? value,
  required String label,
  Widget? leading,
  bool selected = false,
  bool enabled = true,
  VoidCallback? onTap,
  String? semanticsLabel,
}) {
  final accent = WeekoStyle.darkOverlayAccent(context);
  final textColor = !enabled
      ? const Color(0x62FFFFFF)
      : selected
      ? accent
      : Colors.white;
  return PopupMenuItem<T>(
    value: value,
    enabled: enabled,
    height: 42,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    onTap: onTap,
    child: Row(
      mainAxisSize: .min,
      children: [
        if (leading != null) ...[
          IconTheme(
            data: IconThemeData(size: 17, color: textColor),
            child: leading,
          ),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            semanticsLabel: semanticsLabel,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              color: textColor,
            ),
          ),
        ),
        if (selected) ...[
          const SizedBox(width: 10),
          Icon(Icons.check_rounded, size: 16, color: accent),
        ],
      ],
    ),
  );
}
