import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';

import 'dart:math';

import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/grouped_setting_list.dart';
import 'package:PiliPlus/pages/setting/widgets/switch_item.dart';
import 'package:PiliPlus/utils/filtering_text.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class PlaySpeedPage extends StatefulWidget {
  const PlaySpeedPage({super.key});

  @override
  State<PlaySpeedPage> createState() => _PlaySpeedPageState();
}

class _PlaySpeedPageState extends State<PlaySpeedPage> {
  late double playSpeedDefault = Pref.playSpeedDefault;
  late double longPressSpeedDefault = Pref.longPressSpeedDefault;
  late List<double> speedList = Pref.speedList;
  late bool enableAutoLongPressSpeed = Pref.enableAutoLongPressSpeed;
  List<({int id, String title, Icon icon})> sheetMenu = [
    (
      id: 1,
      title: '设置为默认倍速',
      icon: const Icon(
        Icons.speed,
        size: 21,
      ),
    ),
    (
      id: 2,
      title: '设置为默认长按倍速',
      icon: const Icon(
        Icons.speed_sharp,
        size: 21,
      ),
    ),
    (
      id: -1,
      title: '删除该项',
      icon: const Icon(
        Icons.delete_outline,
        size: 21,
      ),
    ),
  ];

  Box video = GStorage.video;

  // 添加自定义倍速
  void onAddSpeed() {
    String initialValue = '';
    showDialog(
      context: context,
      builder: (dialogContext) => WeekoDialog(
        title: const Text('添加倍速'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            TextFormField(
              autofocus: true,
              initialValue: initialValue,
              keyboardType: const .numberWithOptions(decimal: true),
              decoration: WeekoStyle.field(dialogContext, '自定义倍速'),
              onChanged: (value) => initialValue = value,
              inputFormatters: FilteringText.decimal,
            ),
          ],
        ),
        actions: WeekoActionRow(
          onCancel: () => Navigator.of(dialogContext).pop(),
          onConfirm: () {
            try {
              final val = double.parse(initialValue);
              if (speedList.contains(val)) {
                SmartDialog.showToast('该倍速已存在');
              } else {
                Navigator.of(dialogContext).pop();
                speedList
                  ..add(val)
                  ..sort();
                video.put(VideoBoxKey.speedsList, speedList);
                setState(() {});
              }
            } catch (e) {
              SmartDialog.showToast(e.toString());
            }
          },
        ),
      ),
    );
  }

  // 设定倍速弹窗
  void showBottomSheet(ThemeData theme, int index) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      clipBehavior: Clip.hardEdge,
      constraints: BoxConstraints(
        maxWidth: min(640, MediaQuery.shortestSideOf(context)),
      ),
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            ...sheetMenu.map(
              (item) => ListTile(
                enabled: enableAutoLongPressSpeed && item.id == 2
                    ? false
                    : true,
                onTap: () {
                  Get.back();
                  menuAction(index, item.id);
                },
                minLeadingWidth: 0,
                iconColor: theme.colorScheme.onSurface,
                leading: item.icon,
                title: Text(
                  item.title,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ),
            SizedBox(height: 25 + MediaQuery.viewPaddingOf(context).bottom),
          ],
        );
      },
    );
  }

  //
  void menuAction(int index, int id) {
    double speed = speedList[index];
    // 设置
    if (id == 1) {
      // 设置默认倍速
      playSpeedDefault = speed;
      video.put(VideoBoxKey.playSpeedDefault, playSpeedDefault);
    } else if (id == 2) {
      // 设置默认长按倍速
      longPressSpeedDefault = speed;
      video.put(VideoBoxKey.longPressSpeedDefault, longPressSpeedDefault);
    } else if (id == -1) {
      if ([
        1.0,
        playSpeedDefault,
        longPressSpeedDefault,
      ].contains(speed)) {
        SmartDialog.showToast('不支持删除默认倍速');
        return;
      }
      speedList.removeAt(index);
      video.put(VideoBoxKey.speedsList, speedList);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MxProgressiveScaffold(
      title: const Text('倍速设置'),
      actions: [
        MxToolbarActions(
          children: [
            TextButton(
              onPressed: () async {
                await video.delete(VideoBoxKey.speedsList);
                speedList = Pref.speedList;
                setState(() {});
              },
              child: const Text('重置'),
            ),
          ],
        ),
      ],
      body: ViewSafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            WeekoStyle.pageInset,
            MxProgressiveScaffold.topInsetOf(context) + 8,
            WeekoStyle.pageInset,
            MediaQuery.viewPaddingOf(context).bottom + 24,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: WeekoStyle.sectionSpacing,
                children: [
                  WeekoSection(
                    title: '默认与长按倍速',
                    child: WeekoRowStyle(
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          ListTile(
                            title: const Text('默认倍速'),
                            trailing: Text(
                              '${playSpeedDefault}x',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          mxSettingTarget(
                            mxSettingRouteTarget(context),
                            'playSpeedSet:动态长按倍速',
                            SetSwitchItem(
                              title: '动态长按倍速',
                              subtitle: '根据默认倍速长按时自动双倍',
                              setKey: SettingBoxKey.enableAutoLongPressSpeed,
                              defaultVal: enableAutoLongPressSpeed,
                              onChanged: (val) => setState(
                                () => enableAutoLongPressSpeed = val,
                              ),
                            ),
                          ),
                          if (!enableAutoLongPressSpeed)
                            ListTile(
                              title: const Text('默认长按倍速'),
                              trailing: Text(
                                '${longPressSpeedDefault}x',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  WeekoSection(
                    title: '倍速列表',
                    trailing: TextButton(
                      onPressed: onAddSpeed,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('添加'),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: .start,
                        spacing: 12,
                        children: [
                          Text(
                            '点击下方倍速可设为默认（长按）倍速或删除',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Wrap(
                            alignment: WrapAlignment.start,
                            spacing: 8,
                            runSpacing: 8,
                            children: List.generate(
                              speedList.length,
                              (index) => TextButton(
                                style:
                                    WeekoStyle.actionStyle(
                                      context,
                                      filled: true,
                                    ).copyWith(
                                      shape: const WidgetStatePropertyAll(
                                        G2ShapeBorder(
                                          radius: WeekoStyle.controlRadius,
                                        ),
                                      ),
                                    ),
                                onPressed: () => showBottomSheet(theme, index),
                                child: Text('${speedList[index]}x'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
