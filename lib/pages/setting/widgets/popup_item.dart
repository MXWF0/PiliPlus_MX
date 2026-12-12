import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/models/common/enum_with_label.dart';
import 'package:PiliPlus/mx/design/mx_popover_menu.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

typedef PopupMenuItemSelected<T> = void Function(
  T value,
  VoidCallback setState,
);

List<PopupMenuEntry<T>> enumItemBuilder<T extends EnumWithLabel>(
  Iterable<T> items,
) => items.map((e) => PopupMenuItem(value: e, child: Text(e.label))).toList();

enum DescPosType { subtitle, title, trailing }

class PopupListTile<T> extends StatefulWidget {
  const PopupListTile({
    super.key,
    this.dense,
    this.safeArea = true,
    this.enabled = true,
    this.leading,
    required this.title,
    this.descPosType = .subtitle,
    required this.value,
    required this.itemBuilder,
    required this.onSelected,
    this.titleStyle,
    this.descStyle,
  });

  final bool? dense;
  final bool safeArea;
  final bool enabled;
  final Widget? leading;
  final Widget title;

  final DescPosType descPosType;
  final ValueGetter<(T, String)> value;
  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T> onSelected;
  final TextStyle? titleStyle;
  final TextStyle? descStyle;

  @override
  State<PopupListTile<T>> createState() => _PopupListTileState<T>();
}

class _PopupListTileState<T> extends State<PopupListTile<T>> {
  final _trailingKey = GlobalKey();

  void _showButtonMenu(TapUpDetails details, T value) {
    final entries = widget.itemBuilder(context);
    final options = <MxMenuOption<T>>[];
    var canUsePopover = entries.isNotEmpty;
    for (final entry in entries) {
      if (entry is PopupMenuItem<T> && entry.value != null) {
        final itemValue = entry.value as T;
        final child = entry.child;
        options.add(
          MxMenuOption<T>(
            value: itemValue,
            label: child is Text ? (child.data ?? '') : '',
            child: child,
            enabled: entry.enabled,
            onTap: entry.onTap,
          ),
        );
      } else {
        canUsePopover = false;
        break;
      }
    }

    if (canUsePopover) {
      final trailingContext = _trailingKey.currentContext;
      final anchor = trailingContext != null
          ? mxAnchorFromContext(trailingContext)
          : details.globalPosition;
      showMxPopoverMenu<T>(
        context: context,
        anchor: anchor,
        items: options,
        selectedValue: value,
      ).then<void>((newValue) {
        if (!mounted) return;
        if (newValue == null || newValue == value) return;
        widget.onSelected(newValue, _refresh);
      });
      return;
    }

    final thisOffset = details.globalPosition - details.localPosition;
    final dx = details.globalPosition.dx + 1;
    showMenu<T>(
      context: context,
      position: RelativeRect.fromLTRB(dx, thisOffset.dy + 5, dx, 0),
      items: entries,
      initialValue: value,
      requestFocus: false,
    ).then<void>((newValue) {
      if (!mounted) return;
      if (newValue == null || newValue == value) return;
      widget.onSelected(newValue, _refresh);
    });
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rowStyle = WeekoRowStyle.maybeOf(context);
    final (value, descStr) = widget.value();
    Widget title = rowStyle?.title(widget.title) ?? widget.title;
    Widget? subtitle;
    Widget? trailing;
    final descColor = widget.enabled
        ? (rowStyle == null
              ? theme.colorScheme.secondary
              : theme.colorScheme.onSurfaceVariant)
        : theme.disabledColor;
    final desc = Text(
      descStr,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (widget.descStyle ?? theme.textTheme.labelMedium!).copyWith(
        color: descColor,
      ),
    );
    if (rowStyle != null && widget.descPosType == DescPosType.subtitle) {
      trailing = KeyedSubtree(
        key: _trailingKey,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Flexible(child: desc),
              Icon(
                Icons.unfold_more_rounded,
                size: 16,
                color: descColor,
              ),
            ],
          ),
        ),
      );
    } else {
      switch (widget.descPosType) {
        case DescPosType.subtitle:
          subtitle = desc;
        case DescPosType.title:
          title = Row(
            spacing: 12,
            mainAxisSize: .min,
            children: [title, desc],
          );
        case DescPosType.trailing:
          trailing = KeyedSubtree(
            key: _trailingKey,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Flexible(child: desc),
                  Icon(
                    Icons.unfold_more_rounded,
                    size: 16,
                    color: descColor,
                  ),
                ],
              ),
            ),
          );
      }
    }
    return ListTile(
      dense: widget.dense,
      contentPadding: rowStyle == null ? null : WeekoStyle.rowPadding,
      safeArea: widget.safeArea,
      enabled: widget.enabled,
      onTapUp: (details) => _showButtonMenu(details, value),
      leading: rowStyle?.showLeading == false ? null : widget.leading,
      title: title,
      titleTextStyle: widget.titleStyle ?? theme.textTheme.titleMedium,
      subtitle: subtitle,
      trailing: trailing,
    );
  }
}
