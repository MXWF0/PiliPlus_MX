import 'dart:io' show Platform;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/animated_height.dart';
import 'package:PiliPlus/common/widgets/color_palette.dart';
import 'package:PiliPlus/main.dart' show MyApp;
import 'package:PiliPlus/models/common/theme/palette_style.dart';
import 'package:PiliPlus/models/common/theme/theme_color_type.dart';
import 'package:PiliPlus/models/common/theme/theme_type.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/acrylic_preview.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/theme_reveal.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/grouped_setting_list.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/pages/setting/slide_color_picker.dart';
import 'package:PiliPlus/pages/setting/widgets/popup_item.dart';
import 'package:PiliPlus/pages/setting/widgets/select_dialog.dart';
import 'package:PiliPlus/pages/setting/widgets/switch_item.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class ColorSelectPage extends StatefulWidget {
  const ColorSelectPage({super.key});

  @override
  State<ColorSelectPage> createState() => _ColorSelectPageState();
}

class Item {
  Item({
    required this.expandedValue,
    required this.headerValue,
    this.isExpanded = false,
  });

  String expandedValue;
  String headerValue;
  bool isExpanded;
}

class _ColorSelectPageState extends State<ColorSelectPage> {
  final ctr = Get.put(_ColorSelectController());
  AppPaletteStyle _paletteStyle = Pref.paletteStyle;

  Future<void> _onChanged([bool? val]) async {
    val ??= !ctr.dynamicColor.value;
    if (val && !await MyApp.initPlatformState()) {
      SmartDialog.showToast('设备可能不支持动态取色');
      if (kReleaseMode) {
        return;
      }
    }
    ctr.dynamicColor.value = val;
    await GStorage.setting.put(SettingBoxKey.dynamicColor, val);
    Get.updateMyAppTheme();
  }

  late ThemeData theme;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    theme = Theme.of(context);
  }

  @override
  Widget build(BuildContext context) {
    MxConfigScope.watch(context, MxConfigBus.domainOf(SettingBoxKey.liquidGlass));
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final titleStyle = theme.textTheme.titleMedium!;
    final subTitleStyle = theme.textTheme.labelMedium!.copyWith(
      color: theme.colorScheme.outline,
    );
    final highlightKey = mxSettingRouteTarget(context);
    final safe = MediaQuery.viewPaddingOf(context);
    return MxProgressiveScaffold(
      title: const Text('选择应用主题'),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          safe.left + WeekoStyle.pageInset,
          MxProgressiveScaffold.topInsetOf(context) + 8,
          safe.right + WeekoStyle.pageInset,
          safe.bottom + 24,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: WeekoStyle.sectionSpacing,
              children: [
                WeekoSection(
                  title: '主题与配色',
                  child: WeekoRowStyle(
                    child: Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        ListTile(
                          onTap: () async {
                            final result = await showDialog<ThemeType>(
                              context: context,
                              builder: (context) => SelectDialog<ThemeType>(
                                title: '主题模式',
                                value: ctr.themeType.value,
                                values: ThemeType.values
                                    .map((e) => (e, e.label))
                                    .toList(),
                              ),
                            );
                            if (result != null && context.mounted) {
                              ThemeReveal.change(result.toThemeMode, () {
                                try {
                                  Get.find<MineController>().themeType.value =
                                      result;
                                } catch (_) {}
                                ctr.themeType.value = result;
                                GStorage.setting.put(
                                  SettingBoxKey.themeMode,
                                  result.index,
                                );
                                Get.changeThemeMode(
                                  ThemeUtils.themeMode = result.toThemeMode,
                                );
                              });
                            }
                          },
                          title: Text('主题模式', style: titleStyle),
                          subtitle: Obx(
                            () => Text(
                              '当前模式：${ctr.themeType.value.label}',
                              style: subTitleStyle,
                            ),
                          ),
                        ),
                        mxSettingTarget(
                          highlightKey,
                          'colorSetting:调色板风格',
                          Obx(
                            () => PopupListTile<AppPaletteStyle>(
                              enabled: !ctr.dynamicColor.value,
                              title: const Text('调色板风格'),
                              value: () => (
                                _paletteStyle,
                                _paletteStyle.label,
                              ),
                              itemBuilder: (_) => AppPaletteStyle.values
                                  .map(
                                    (e) => PopupMenuItem(
                                      value: e,
                                      child: Text(e.label),
                                    ),
                                  )
                                  .toList(),
                              onSelected: (value, refresh) {
                                setState(() {
                                  _paletteStyle = value;
                                });
                                refresh();
                                GStorage.setting
                                    .put(
                                      SettingBoxKey.schemeVariant,
                                      value.storageValue,
                                    )
                                    .whenComplete(Get.updateMyAppTheme);
                              },
                            ),
                          ),
                        ),
                        if (!Platform.isIOS)
                          mxSettingTarget(
                            highlightKey,
                            'colorSetting:动态取色',
                            Obx(
                              () => SettingsSwitchRow(
                                title: '动态取色',
                                value: ctr.dynamicColor.value,
                                onChanged: _onChanged,
                              ),
                            ),
                          ),
                        mxSettingTarget(
                          highlightKey,
                          'colorSetting:柔和动态色',
                          SetSwitchItem(
                            title: '柔和动态色',
                            subtitle: '降低主题强调色饱和度，保持原亮度',
                            setKey: SettingBoxKey.softDynamicColors,
                            onChanged: (_) => Get.updateMyAppTheme(),
                          ),
                        ),
                        Obx(
                          () => AnimatedHeightWidgetExt(
                            expand: !ctr.dynamicColor.value,
                            duration: duration,
                            curve: Curves.easeOutCubic,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: _buildColorPanel(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                WeekoSection(
                  title: '浮层材质',
                  child: WeekoRowStyle(
                    child: Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        mxSettingTarget(
                          highlightKey,
                          'colorSetting:高级材质',
                          SetSwitchItem(
                            title: '高级材质',
                            subtitle: '应用于悬浮导航栏、搜索栏、菜单和弹窗',
                            setKey: SettingBoxKey.advancedMaterials,
                            onChanged: (val) {
                              ctr.advancedMaterials.value = val;
                              Get.updateMyAppTheme();
                            },
                          ),
                        ),
                        mxSettingTarget(
                          highlightKey,
                          'colorSetting:液态玻璃',
                          _materialChoice(duration),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                          child: Obx(
                            () => MxAcrylicPreview(
                              enabled: ctr.advancedMaterials.value,
                              opacity: theme.brightness == Brightness.dark
                                  ? ctr.advancedMaterialDarkOpacity.value
                                  : ctr.advancedMaterialLightOpacity.value,
                              blur: ctr.advancedMaterialBlur.value,
                            ),
                          ),
                        ),
                        mxSettingTarget(
                          highlightKey,
                          'colorSetting:材质不透明度',
                          Builder(
                            builder: (context) {
                              final brightness = Theme.of(context).brightness;
                              final isDark = brightness == Brightness.dark;
                              final defaultOpacity =
                                  AdvancedMaterials.defaultOpacityFor(
                                    brightness,
                                  );
                              final defaultPercent = (defaultOpacity * 100)
                                  .round();
                              final opacityRx = isDark
                                  ? ctr.advancedMaterialDarkOpacity
                                  : ctr.advancedMaterialLightOpacity;
                              final opacityKey = isDark
                                  ? SettingBoxKey.advancedMaterialDarkOpacity
                                  : SettingBoxKey.advancedMaterialLightOpacity;
                              return Obx(
                                () => AnimatedHeightWidgetExt(
                                  expand: ctr.advancedMaterials.value,
                                  duration: duration,
                                  curve: Curves.easeOutCubic,
                                  child: Column(
                                    crossAxisAlignment: .stretch,
                                    children: [
                                      WeekoSliderTile(
                                        label: '材质不透明度',
                                        valueText:
                                            '${(opacityRx.value * 100).round()}%',
                                        value: opacityRx.value,
                                        min: AdvancedMaterials.minOpacity,
                                        max: AdvancedMaterials.maxOpacity,
                                        divisions: 80,
                                        inputScale: 100,
                                        inputDecimals: 0,
                                        inputSuffix: '%',
                                        resetTooltip: '恢复默认 ($defaultPercent%)',
                                        onChanged: (val) {
                                          opacityRx.value =
                                              (val * 100).round() / 100;
                                        },
                                        onChangeEnd: (val) async {
                                          final rounded =
                                              (val * 100).round() / 100;
                                          opacityRx.value = rounded;
                                          await GStorage.setting.put(
                                            opacityKey,
                                            rounded,
                                          );
                                          Get.updateMyAppTheme();
                                        },
                                        onReset: () async {
                                          opacityRx.value = defaultOpacity;
                                          await GStorage.setting.put(
                                            opacityKey,
                                            defaultOpacity,
                                          );
                                          Get.updateMyAppTheme();
                                        },
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          WeekoStyle.rowInset,
                                          0,
                                          WeekoStyle.rowInset,
                                          10,
                                        ),
                                        child: Text(
                                          '${isDark ? '深色' : '浅色'}模式默认 $defaultPercent%，数值越低越通透。点按百分比可输入。',
                                          style: subTitleStyle,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        mxSettingTarget(
                          highlightKey,
                          'colorSetting:模糊半径',
                          Obx(
                            () => AnimatedHeightWidgetExt(
                              expand: ctr.advancedMaterials.value,
                              duration: duration,
                              curve: Curves.easeOutCubic,
                              child: Column(
                                crossAxisAlignment: .stretch,
                                children: [
                                  WeekoSliderTile(
                                    label: '模糊半径',
                                    valueText:
                                        '${ctr.advancedMaterialBlur.value.round()}',
                                    value: ctr.advancedMaterialBlur.value,
                                    min: AdvancedMaterials.minBlur,
                                    max: AdvancedMaterials.maxBlur,
                                    divisions: 30,
                                    inputScale: 1,
                                    inputDecimals: 0,
                                    inputSuffix: '',
                                    resetTooltip:
                                        '恢复默认 (${AdvancedMaterials.defaultBlur.round()})',
                                    onChanged: (val) {
                                      ctr.advancedMaterialBlur.value = val
                                          .roundToDouble();
                                    },
                                    onChangeEnd: (val) async {
                                      final rounded = val.roundToDouble();
                                      ctr.advancedMaterialBlur.value = rounded;
                                      await GStorage.setting.put(
                                        SettingBoxKey.advancedMaterialBlur,
                                        rounded,
                                      );
                                      Get.updateMyAppTheme();
                                    },
                                    onReset: () async {
                                      ctr.advancedMaterialBlur.value =
                                          AdvancedMaterials.defaultBlur;
                                      await GStorage.setting.put(
                                        SettingBoxKey.advancedMaterialBlur,
                                        AdvancedMaterials.defaultBlur,
                                      );
                                      Get.updateMyAppTheme();
                                    },
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      WeekoStyle.rowInset,
                                      0,
                                      WeekoStyle.rowInset,
                                      10,
                                    ),
                                    child: Text(
                                      '默认 ${AdvancedMaterials.defaultBlur.round()}，数值越低背景越清晰。点按数值可输入。',
                                      style: subTitleStyle,
                                    ),
                                  ),
                                ],
                              ),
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
    );
  }

  Widget _materialChoice(Duration duration) {
    final supported = AdvancedMaterials.isVariableBlurSupported;
    final liquid = supported && Pref.liquidGlass;
    return Padding(
      padding: WeekoStyle.rowPadding,
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 6,
        children: [
          SegmentedButton<bool>(
            expandedInsets: EdgeInsets.zero,
            style: ButtonStyle(
              animationDuration: duration,
              side: WidgetStatePropertyAll(
                BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            segments: [
              const ButtonSegment(value: false, label: Text('亚克力')),
              ButtonSegment(
                value: true,
                label: const Text('液态玻璃'),
                enabled: supported,
              ),
            ],
            selected: {liquid},
            onSelectionChanged: (selection) async {
              await GStorage.putSetting(SettingBoxKey.liquidGlass, selection.single);
              Get.updateMyAppTheme();
            },
          ),
          Obx(() {
            final enabled = ctr.advancedMaterials.value;
            final hint = !supported
                ? '当前渲染器不支持背景折射，仅可使用亚克力。'
                : !enabled
                ? '开启高级材质后应用所选效果。'
                : liquid
                ? '边缘折射背景，按压时高光跟随手指移动。'
                : '柔和模糊背景，保留细腻的磨砂质感。';
            return Text(
              hint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildColorPanel() {
    final currentColor = ctr.currentColor.value;
    return Wrap(
      spacing: 22,
      runSpacing: 18,
      alignment: .center,
      children: [
        Builder(
          builder: (context) {
            final isCurr = currentColor > colorThemeTypes.length;
            final color = isCurr
                ? Color(currentColor)
                : colorThemeTypes[currentColor].color;
            return GestureDetector(
              behavior: .opaque,
              onTap: () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => WeekoDialog(
                    contentPadding: const .symmetric(vertical: 16),
                    title: const Text('自定义主题色'),
                    content: SlideColorPicker(
                      color: color,
                      onChanged: (Color? color) {
                        if (color != null) {
                          final res = color.toARGB32();
                          ctr.currentColor.value = res;
                          GStorage.setting
                              .put(SettingBoxKey.customColor, res)
                              .whenComplete(Get.updateMyAppTheme);
                        }
                      },
                    ),
                    actions: WeekoActionRow(
                      onCancel: () => Navigator.of(dialogContext).pop(),
                      cancelLabel: '关闭',
                    ),
                  ),
                );
              },
              child: Column(
                spacing: 3,
                children: [
                  ColorPalette(
                    colorScheme: _paletteStyle.buildColorScheme(
                      color,
                      theme.brightness,
                    ),
                    selected: isCurr,
                  ),
                  Text(
                    '自定义',
                    style: TextStyle(
                      fontSize: 12,
                      color: isCurr ? null : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        ...colorThemeTypes.mapIndexed(
          (i, e) {
            final color = e.color;
            final isCurr = currentColor == i;
            return GestureDetector(
              behavior: .opaque,
              onTap: () {
                ctr.currentColor.value = i;
                GStorage.setting
                    .put(SettingBoxKey.customColor, i)
                    .whenComplete(Get.updateMyAppTheme);
              },
              child: Column(
                spacing: 3,
                children: [
                  ColorPalette(
                    colorScheme: _paletteStyle.buildColorScheme(
                      color,
                      theme.brightness,
                    ),
                    selected: isCurr,
                  ),
                  Text(
                    e.label,
                    style: TextStyle(
                      fontSize: 12,
                      color: isCurr ? null : theme.colorScheme.outline,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ColorSelectController extends GetxController {
  final RxBool dynamicColor = Pref.dynamicColor.obs;
  final RxInt currentColor = Pref.customColor.obs;
  final Rx<ThemeType> themeType = Pref.themeType.obs;
  final RxBool advancedMaterials = Pref.advancedMaterials.obs;
  final RxDouble advancedMaterialLightOpacity =
      Pref.advancedMaterialLightOpacity.obs;
  final RxDouble advancedMaterialDarkOpacity =
      Pref.advancedMaterialDarkOpacity.obs;
  final RxDouble advancedMaterialBlur = Pref.advancedMaterialBlur.obs;
}
