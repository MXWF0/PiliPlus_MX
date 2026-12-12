import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class NormalItem extends StatefulWidget {
  final String? title;
  final ValueGetter<String>? getTitle;
  final String? subtitle;
  final ValueGetter<String>? getSubtitle;
  final Widget? leading;
  final Widget Function(ThemeData theme)? getTrailing;
  final void Function(BuildContext context, VoidCallback setState)? onTap;
  final EdgeInsetsGeometry? contentPadding;
  final TextStyle? titleStyle;

  const NormalItem({
    this.title,
    this.getTitle,
    this.subtitle,
    this.getSubtitle,
    this.leading,
    this.getTrailing,
    this.onTap,
    this.contentPadding,
    this.titleStyle,
    super.key,
  }) : assert(title != null || getTitle != null);

  @override
  State<NormalItem> createState() => _NormalItemState();
}

class _NormalItemState extends State<NormalItem> {
  @override
  Widget build(BuildContext context) {
    late final theme = Theme.of(context);
    final rowStyle = WeekoRowStyle.maybeOf(context);
    Widget? subtitle;
    if ((widget.subtitle ?? widget.getSubtitle?.call()) case final text?) {
      subtitle = Text(
        text,
        style: theme.textTheme.labelMedium!.copyWith(
          color: rowStyle == null
              ? theme.colorScheme.outline
              : theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    final title = Text(
      widget.title ?? widget.getTitle!(),
      style: widget.titleStyle ?? theme.textTheme.titleMedium!,
    );
    return ListTile(
      contentPadding: rowStyle == null
          ? widget.contentPadding
          : WeekoStyle.rowPadding,
      onTap: widget.onTap == null
          ? null
          : () => widget.onTap!(context, refresh),
      title: rowStyle?.title(title) ?? title,
      subtitle: subtitle,
      leading: rowStyle?.showLeading == false ? null : widget.leading,
      trailing: widget.getTrailing?.call(theme),
    );
  }

  void refresh() {
    if (mounted) {
      setState(() {});
    }
  }
}
