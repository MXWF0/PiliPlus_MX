import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:material_ui/material_ui.dart';

class ActionRowLineItem extends StatelessWidget {
  const ActionRowLineItem({
    super.key,
    required this.selectStatus,
    this.onTap,
    this.text,
    this.iconData,
    this.icon,
  });
  final bool selectStatus;
  final VoidCallback? onTap;
  final String? text;
  final IconData? iconData;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final OutlinedBorder shape = AdvancedMaterials.isEnabled(context)
        ? const StadiumBorder()
        : const G2ShapeBorder(radius: WeekoStyle.controlRadius);
    final fgColor = selectStatus
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;
    return _PlayerAction(
      selected: selectStatus,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: () {
          feedBack();
          onTap?.call();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              if (iconData != null)
                Icon(iconData, size: 14, color: fgColor)
              else
                ?icon,
              Text(
                text!,
                style: TextStyle(fontSize: 13, color: fgColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ActionIconItem extends StatelessWidget {
  const ActionIconItem({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.iconData,
  });

  final String tooltip;
  final VoidCallback onTap;
  final IconData iconData;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return Tooltip(
      message: tooltip,
      child: _PlayerAction(
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            feedBack();
            onTap();
          },
          child: Padding(
            padding: const .all(7),
            child: Icon(
              iconData,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerAction extends StatelessWidget {
  const _PlayerAction({
    required this.shape,
    required this.child,
    this.selected = false,
  });
  final OutlinedBorder shape;
  final Widget child;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final fill = selected ? WeekoStyle.accentFill(colors) : Colors.transparent;
    final glass = AdvancedMaterials.isEnabled(context);
    final button = Material(
      shape: shape,
      clipBehavior: Clip.antiAlias,
      color: glass || selected
          ? fill
          : WeekoStyle.tonal(colors.surfaceContainerLow, colors.onSurface, .05),
      child: child,
    );
    return MxPressMotion(
      child: glass ? MxIslandSurface(shape: shape, child: button) : button,
    );
  }
}
