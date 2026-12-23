import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> showConfirmDialog({
  required BuildContext context,
  required Widget title,
  Widget? content,
  // @Deprecated('use `bool result = await showConfirmDialog()` instead')
  VoidCallback? onConfirm,
  String confirmLabel = '确认',
  String cancelLabel = '取消',
  bool destructive = false,
}) async {
  return await showDialog<bool>(
        context: context,
        animationStyle: WeekoStyle.dialogMotion(context),
        builder: (dialogContext) => WeekoDialog(
          title: title,
          content: content,
          actions: WeekoActionRow(
            onCancel: () => Navigator.of(dialogContext).pop(false),
            onConfirm: () {
              Navigator.of(dialogContext).pop(true);
              onConfirm?.call();
            },
            cancelLabel: cancelLabel,
            confirmLabel: confirmLabel,
            destructive: destructive,
          ),
        ),
      ) ??
      false;
}

Widget _statusItem({
  required bool enabled,
  required String text,
  TextStyle? titleStyle,
  required VoidCallback onTap,
}) {
  return ListTile(
    minTileHeight: WeekoStyle.minActionHeight,
    contentPadding: WeekoStyle.rowPadding,
    enabled: enabled,
    title: Text(
      '标记为 $text',
      style: titleStyle ?? const TextStyle(fontSize: 15),
    ),
    trailing: !enabled ? const Icon(size: 20, Icons.check) : null,
    onTap: onTap,
  );
}

void showPgcFollowDialog({
  required BuildContext context,
  required String type,
  required int followStatus,
  required ValueChanged<int> onUpdateStatus,
}) {
  showDialog(
    context: context,
    animationStyle: WeekoStyle.dialogMotion(context),
    builder: (dialogContext) {
      final colors = ColorScheme.of(dialogContext);
      return SimpleDialog(
        clipBehavior: Clip.antiAlias,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ...const [
            (followStatus: 3, title: '看过'),
            (followStatus: 2, title: '在看'),
            (followStatus: 1, title: '想看'),
          ].map(
            (item) => _statusItem(
              enabled: followStatus != item.followStatus,
              text: item.title,
              onTap: () {
                Get.back();
                onUpdateStatus(item.followStatus);
              },
            ),
          ),
          ListTile(
            minTileHeight: WeekoStyle.minActionHeight,
            contentPadding: WeekoStyle.rowPadding,
            title: Text(
              '取消$type',
              style: TextStyle(fontSize: 15, color: colors.error),
            ),
            onTap: () {
              Get.back();
              onUpdateStatus(-1);
            },
          ),
        ],
      );
    },
  );
}
