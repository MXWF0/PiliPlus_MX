import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/button/icon_button.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/pages/setting/widgets/switch_item.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/menu_row.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/utils/danmaku_options.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

mixin HeaderMixin<T extends StatefulWidget> on State<T> {
  PlPlayerController get plPlayerController;

  bool get isFullScreen => plPlayerController.isFullScreen.value;

  ThemeData? get theme {
    if (plPlayerController.darkVideoPage) {
      return ThemeUtils.darkTheme;
    }
    return null;
  }

  Future<void>? showBottomSheet(
    StatefulWidgetBuilder builder, {
    ValueGetter<EdgeInsets>? padding,
  }) {
    final theme = this.theme ?? Theme.of(context);
    return PageUtils.showVideoBottomSheet(
      context,
      maxWidth: 512,
      padding: padding,
      panelTheme: AdvancedMaterials.playerTheme(
        theme,
        enabled: AdvancedMaterials.isEnabled(context),
      ),
      child: StatefulBuilder(builder: builder),
    );
  }

  Widget resetBtn(ThemeData theme, Object def, VoidCallback onPressed) {
    return iconButton(
      tooltip: '默认值: $def',
      icon: const Icon(Icons.refresh),
      onPressed: onPressed,
      iconColor: theme.colorScheme.outline,
      size: 24,
      iconSize: 24,
    );
  }

  /// 弹幕功能
  void showSetDanmaku({bool isLive = false}) {
    // 屏蔽类型
    const blockTypesList = [
      (value: 2, label: '滚动'),
      (value: 5, label: '顶部'),
      (value: 4, label: '底部'),
      (value: 6, label: '彩色'),
      (value: 7, label: '高级'),
    ];

    final danmakuController = plPlayerController.danmakuController;

    final isFullScreen = this.isFullScreen;

    showBottomSheet(
      (context, setState) {
        final theme = Theme.of(context);

        void setOptions() => danmakuController?.updateOption(
          DanmakuOptions.get(
            notFullscreen: !isFullScreen,
            speed: plPlayerController.playbackSpeed,
          ),
        );

        void updateLineHeight(double val) {
          DanmakuOptions.danmakuLineHeight = val.toPrecision(1);
          setState(() {});
          setOptions();
        }

        void updateDuration(double val) {
          DanmakuOptions.danmakuDuration = val.toPrecision(1);
          setState(() {});
          setOptions();
        }

        void updateStaticDuration(double val) {
          DanmakuOptions.danmakuStaticDuration = val.toPrecision(1);
          setState(() {});
          setOptions();
        }

        void updateFontSizeFS(double val) {
          DanmakuOptions.danmakuFontScaleFS = val.toPrecision(2);
          setState(() {});
          if (isFullScreen) {
            setOptions();
          }
        }

        void updateFontSize(double val) {
          DanmakuOptions.danmakuFontScale = val.toPrecision(2);
          setState(() {});
          if (!isFullScreen) {
            setOptions();
          }
        }

        void updateStrokeWidth(double val) {
          DanmakuOptions.danmakuStrokeWidth = val.toPrecision(1);
          setState(() {});
          setOptions();
        }

        void updateFontWeight(double val) {
          DanmakuOptions.danmakuFontWeight = val.round();
          setState(() {});
          setOptions();
        }

        void updateOpacity(double val) {
          plPlayerController.danmakuOpacity.value = val.toPrecision(2);
          setState(() {});
        }

        void updateShowArea(double val) {
          DanmakuOptions.danmakuShowArea = val.toPrecision(2);
          setState(() {});
          setOptions();
        }

        void updateDanmakuWeight(double val) {
          DanmakuOptions.danmakuWeight = val.round();
          setState(() {});
        }

        void onUpdateBlockType(int blockType, bool blocked) {
          if (blocked) {
            DanmakuOptions.blockTypes.remove(blockType);
          } else {
            DanmakuOptions.blockTypes.add(blockType);
          }
          DanmakuOptions.blockColorful = DanmakuOptions.blockTypes.contains(6);
          setState(() {});
          setOptions();
        }

        return WeekoSheetSurface(
          child: Column(
            children: [
              const WeekoSheetHeader(title: '弹幕设置'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    WeekoStyle.pageInset,
                    4,
                    WeekoStyle.pageInset,
                    20,
                  ),
                  children: [
                    if (!isLive) ...[
                      const WeekoSection(
                        title: '精选与折叠',
                        child: Column(
                          children: [
                            SetSwitchItem(
                              title: '智能折叠',
                              setKey: SettingBoxKey.danmakuSmartFold,
                            ),
                            SetSwitchItem(
                              title: '精选弹幕',
                              setKey: SettingBoxKey.danmakuFeaturedOnly,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    WeekoSection(
                      title: '屏蔽与过滤',
                      trailing: isLive
                          ? null
                          : TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => Get
                                ..back()
                                ..toNamed(
                                  '/danmakuBlock',
                                  arguments: plPlayerController,
                                ),
                              child: Text(
                                "屏蔽管理(${plPlayerController.filters.count})",
                              ),
                            ),
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          if (!isLive)
                            WeekoSliderTile(
                              label: '智能云屏蔽',
                              valueText: '${DanmakuOptions.danmakuWeight} 级',
                              value: DanmakuOptions.danmakuWeight.toDouble(),
                              min: 0,
                              max: 11,
                              divisions: 11,
                              sliderLabel: DanmakuOptions.danmakuWeight
                                  .toString(),
                              inputDecimals: 0,
                              inputSuffix: '级',
                              onChanged: updateDanmakuWeight,
                            ),
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              WeekoStyle.rowInset,
                              10,
                              WeekoStyle.rowInset,
                              6,
                            ),
                            child: Text(
                              '按类型屏蔽',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          SingleChildScrollView(
                            scrollDirection: .horizontal,
                            padding: const EdgeInsets.fromLTRB(
                              WeekoStyle.rowInset,
                              2,
                              WeekoStyle.rowInset,
                              14,
                            ),
                            child: Row(
                              spacing: 8,
                              children: blockTypesList.map((e) {
                                final blocked = DanmakuOptions.blockTypes
                                    .contains(e.value);
                                return ActionRowLineItem(
                                  onTap: () =>
                                      onUpdateBlockType(e.value, blocked),
                                  text: e.label,
                                  selectStatus: blocked,
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    WeekoSection(
                      title: '弹幕行为',
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ActionRowLineItem(
                              selectStatus: DanmakuOptions.danmakuMassiveMode,
                              onTap: () {
                                DanmakuOptions.danmakuMassiveMode =
                                    !DanmakuOptions.danmakuMassiveMode;
                                setState(() {});
                                setOptions();
                              },
                              text: '海量弹幕',
                            ),
                            ActionRowLineItem(
                              selectStatus: DanmakuOptions.danmakuStatic2Scroll,
                              onTap: () {
                                DanmakuOptions.danmakuStatic2Scroll =
                                    !DanmakuOptions.danmakuStatic2Scroll;
                                setState(() {});
                                setOptions();
                              },
                              text: '固定转滚动',
                            ),
                            ActionRowLineItem(
                              selectStatus: DanmakuOptions.danmakuFixedV,
                              onTap: () {
                                DanmakuOptions.danmakuFixedV =
                                    !DanmakuOptions.danmakuFixedV;
                                setState(() {});
                                setOptions();
                              },
                              text: '滚动弹幕固定速度',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    WeekoSection(
                      title: '外观与排版',
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          WeekoSliderTile(
                            label: '显示区域',
                            valueText:
                                '${(DanmakuOptions.danmakuShowArea * 100).round()}%',
                            value: DanmakuOptions.danmakuShowArea,
                            min: 0.1,
                            max: 1,
                            divisions: 9,
                            sliderLabel:
                                '${(DanmakuOptions.danmakuShowArea * 100).round()}%',
                            inputScale: 100,
                            inputDecimals: 0,
                            inputSuffix: '%',
                            onChanged: updateShowArea,
                            resetTooltip: '默认值: 50%',
                            onReset: () => updateShowArea(0.5),
                          ),
                          WeekoSliderTile(
                            label: '不透明度',
                            valueText:
                                '${(plPlayerController.danmakuOpacity * 100).round()}%',
                            value: plPlayerController.danmakuOpacity.value,
                            min: 0,
                            max: 1,
                            divisions: 100,
                            sliderLabel:
                                '${(plPlayerController.danmakuOpacity * 100).round()}%',
                            inputScale: 100,
                            inputDecimals: 0,
                            inputSuffix: '%',
                            onChanged: updateOpacity,
                            resetTooltip: '默认值: 100%',
                            onReset: () => updateOpacity(1.0),
                          ),
                          WeekoSliderTile(
                            label: '字体大小',
                            valueText:
                                '${(DanmakuOptions.danmakuFontScale * 100).round()}%',
                            value: DanmakuOptions.danmakuFontScale,
                            min: 0.5,
                            max: 2.5,
                            divisions: 200,
                            sliderLabel:
                                '${(DanmakuOptions.danmakuFontScale * 100).round()}%',
                            inputScale: 100,
                            inputDecimals: 0,
                            inputSuffix: '%',
                            onChanged: updateFontSize,
                            resetTooltip: '默认值: 100%',
                            onReset: () => updateFontSize(1.0),
                          ),
                          WeekoSliderTile(
                            label: '全屏字体大小',
                            valueText:
                                '${(DanmakuOptions.danmakuFontScaleFS * 100).round()}%',
                            value: DanmakuOptions.danmakuFontScaleFS,
                            min: 0.5,
                            max: 2.5,
                            divisions: 200,
                            sliderLabel:
                                '${(DanmakuOptions.danmakuFontScaleFS * 100).round()}%',
                            inputScale: 100,
                            inputDecimals: 0,
                            inputSuffix: '%',
                            onChanged: updateFontSizeFS,
                            resetTooltip: '默认值: 120%',
                            onReset: () => updateFontSizeFS(1.2),
                          ),
                          WeekoSliderTile(
                            label: '字体粗细（可能无法精确调节）',
                            valueText:
                                '${DanmakuOptions.danmakuFontWeight + 1}',
                            value: DanmakuOptions.danmakuFontWeight.toDouble(),
                            min: 0,
                            max: 8,
                            divisions: 8,
                            sliderLabel:
                                '${DanmakuOptions.danmakuFontWeight + 1}',
                            inputOffset: 1,
                            inputDecimals: 0,
                            onChanged: updateFontWeight,
                            resetTooltip: '默认值: 6',
                            onReset: () => updateFontWeight(5),
                          ),
                          WeekoSliderTile(
                            label: '描边粗细',
                            valueText: '${DanmakuOptions.danmakuStrokeWidth}',
                            value: DanmakuOptions.danmakuStrokeWidth,
                            min: 0,
                            max: 5,
                            divisions: 10,
                            sliderLabel: DanmakuOptions.danmakuStrokeWidth
                                .toString(),
                            inputDecimals: 1,
                            onChanged: updateStrokeWidth,
                            resetTooltip: '默认值: 1.5',
                            onReset: () => updateStrokeWidth(1.5),
                          ),
                          WeekoSliderTile(
                            label: '弹幕行高',
                            valueText: '${DanmakuOptions.danmakuLineHeight}',
                            value: DanmakuOptions.danmakuLineHeight,
                            min: 1.0,
                            max: 3.0,
                            inputDecimals: 1,
                            onChanged: updateLineHeight,
                            resetTooltip: '默认值: 1.6',
                            onReset: () => updateLineHeight(1.6),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    WeekoSection(
                      title: '速度与时长',
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          WeekoSliderTile(
                            label: '滚动弹幕时长',
                            valueText: '${DanmakuOptions.danmakuDuration} 秒',
                            value: DanmakuOptions.danmakuDuration,
                            min: 1,
                            max: 50,
                            divisions: 49,
                            sliderLabel: DanmakuOptions.danmakuDuration
                                .toString(),
                            inputDecimals: 1,
                            inputSuffix: '秒',
                            onChanged: updateDuration,
                            resetTooltip: '默认值: 7.0',
                            onReset: () => updateDuration(7.0),
                          ),
                          WeekoSliderTile(
                            label: '静态弹幕时长',
                            valueText:
                                '${DanmakuOptions.danmakuStaticDuration} 秒',
                            value: DanmakuOptions.danmakuStaticDuration,
                            min: 1,
                            max: 50,
                            divisions: 49,
                            sliderLabel: DanmakuOptions.danmakuStaticDuration
                                .toString(),
                            inputDecimals: 1,
                            inputSuffix: '秒',
                            onChanged: updateStaticDuration,
                            resetTooltip: '默认值: 4.0',
                            onReset: () => updateStaticDuration(4.0),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    )?.whenComplete(
      () => DanmakuOptions.save(plPlayerController.danmakuOpacity.value),
    );
  }
}

class MSliderTrackShape extends RoundedRectSliderTrackShape {
  const MSliderTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    SliderThemeData? sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    const double trackHeight = 3;
    final double trackLeft = offset.dx;
    final double trackTop =
        offset.dy + (parentBox.size.height - trackHeight) / 2;
    final double trackWidth = parentBox.size.width;
    return Rect.fromLTWH(trackLeft, trackTop, trackWidth, trackHeight);
  }
}
