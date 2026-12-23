import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class SetSwitchItem extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String setKey;
  final bool defaultVal;
  final ValueChanged<bool>? onChanged;
  final bool needReboot;
  final Widget? leading;
  final void Function(BuildContext context)? onTap;
  final EdgeInsetsGeometry? contentPadding;
  final TextStyle? titleStyle;
  final bool isSplit;

  const SetSwitchItem({
    super.key,
    required this.title,
    this.subtitle,
    required this.setKey,
    this.defaultVal = false,
    this.onChanged,
    this.needReboot = false,
    this.leading,
    this.onTap,
    this.contentPadding,
    this.titleStyle,
    this.isSplit = false,
  });

  @override
  State<SetSwitchItem> createState() => _SetSwitchItemState();
}

class _SetSwitchItemState extends State<SetSwitchItem> {
  bool get val =>
      GStorage.setting.get(widget.setKey, defaultValue: widget.defaultVal);

  Future<void> switchChange([bool? value]) async {
    final next = value ?? !val;

    if (next && widget.setKey == SettingBoxKey.badCertificateCallback) {
      final confirmed = await showConfirmDialog(
        context: context,
        title: const Text('确定禁用 SSL 证书验证？'),
        content: const Text('禁用容易受到中间人攻击'),
      );
      if (!confirmed || !mounted) return;
    }

    await GStorage.putSetting(widget.setKey, next);
    widget.onChanged?.call(next);
    if (widget.needReboot) SmartDialog.showToast('重启生效');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    MxConfigScope.watch(context, MxConfigBus.domainOf(widget.setKey));
    return SettingsSwitchRow(
      title: widget.title,
      subtitle: widget.subtitle,
      leading: widget.leading,
      onTap: widget.onTap,
      contentPadding: widget.contentPadding,
      titleStyle: widget.titleStyle,
      isSplit: widget.isSplit,
      value: val,
      onChanged: switchChange,
    );
  }
}

class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.leading,
    this.onTap,
    this.contentPadding,
    this.titleStyle,
    this.isSplit = false,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? leading;
  final void Function(BuildContext context)? onTap;
  final EdgeInsetsGeometry? contentPadding;
  final TextStyle? titleStyle;
  final bool isSplit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rowStyle = WeekoRowStyle.maybeOf(context);
    final effectiveTitleStyle =
        titleStyle ??
        theme.textTheme.titleMedium!.copyWith(
          color: onTap != null && !value ? theme.colorScheme.outline : null,
        );
    final subTitleStyle = theme.textTheme.labelMedium!.copyWith(
      color: rowStyle == null
          ? theme.colorScheme.outline
          : theme.colorScheme.onSurfaceVariant,
    );

    final switchBtn = Transform.scale(
      scale: 0.8,
      alignment: .centerRight,
      child: MxPressMotion(
        toggle: value,
        depth: .09,
        child: Switch(
          value: value,
          onChanged: onChanged,
        ),
      ),
    );

    final titleText = Text(title, style: effectiveTitleStyle);
    Widget child(Widget? trailing) => ListTile(
      contentPadding: rowStyle == null ? contentPadding : WeekoStyle.rowPadding,
      enabled: onTap == null ? true : value,
      onTap: onTap == null ? () => onChanged(!value) : () => onTap!(context),
      title: rowStyle?.title(titleText) ?? titleText,
      subtitle: subtitle != null ? Text(subtitle!, style: subTitleStyle) : null,
      leading: rowStyle?.showLeading == false ? null : leading,
      trailing: trailing,
    );

    if (isSplit) {
      return Row(
        children: [
          Expanded(child: child(null)),
          if (rowStyle == null)
            SizedBox(
              height: 25,
              child: VerticalDivider(
                width: 1,
                color: theme.colorScheme.outline.withValues(alpha: .3),
              ),
            ),
          Padding(
            padding: EdgeInsets.only(
              left: 4,
              right: rowStyle == null ? 24 : WeekoStyle.rowInset,
            ),
            child: switchBtn,
          ),
        ],
      );
    }

    return child(switchBtn);
  }
}
