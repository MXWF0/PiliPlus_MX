import 'dart:async' show Timer;
import 'dart:convert' show utf8;
import 'dart:io' show Platform;
import 'dart:typed_data' show Uint8List;

import 'package:PiliPlus/common/widgets/button/icon_button.dart';
import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/common/widgets/dialog/report.dart';
import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/marquee.dart';
import 'package:PiliPlus/common/widgets/player_bar.dart';
import 'package:PiliPlus/http/danmaku.dart';
import 'package:PiliPlus/http/danmaku_block.dart';
import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/super_resolution_type.dart';
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/models/common/video/cdn_type.dart';
import 'package:PiliPlus/models/common/video/video_decode_type.dart';
import 'package:PiliPlus/models/video/play/url.dart';
import 'package:PiliPlus/models_new/video/video_play_info/subtitle.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/player/fullscreen_panel.dart';
import 'package:PiliPlus/mx/player/fullscreen_panel_config.dart';
import 'package:PiliPlus/mx/player/fullscreen_top_bar.dart';
import 'package:PiliPlus/mx/player/subtitle_panel.dart';
import 'package:PiliPlus/pages/common/common_intro_controller.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/setting/models/play_settings.dart'
    show showPlayerVolumeDialog;
import 'package:PiliPlus/pages/setting/widgets/popup_item.dart';
import 'package:PiliPlus/pages/setting/widgets/select_dialog.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/introduction/local/controller.dart';
import 'package:PiliPlus/pages/video/introduction/pgc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/action_item.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/menu_row.dart';
import 'package:PiliPlus/pages/video/widgets/header_mixin.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/services/shutdown_timer_service.dart'
    show shutdownTimerService, ShutdownPanel;
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/android/android_helper.dart';
import 'package:PiliPlus/utils/connectivity_utils.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/image_utils.dart';
import 'package:PiliPlus/utils/ios/pip_helper.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/storage_utils.dart';
import 'package:PiliPlus/utils/subtitle_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:collection/collection.dart';
import 'package:easy_debounce/easy_throttle.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide showBottomSheet;
import 'package:media_kit/media_kit.dart' show NativePlayer;

mixin TimeBatteryMixin<T extends StatefulWidget> on State<T> {
  PlPlayerController get plPlayerController;
  late final titleKey = GlobalKey();
  ContextSingleTicker? provider;
  ContextSingleTicker get effectiveProvider => provider ??= ContextSingleTicker(
    context,
    autoStart: () =>
        plPlayerController.showControls.value &&
        !plPlayerController.controlsLock.value,
  );

  bool get isPortrait;
  bool get isFullScreen;
  bool get horizontalScreen;

  Timer? _clock;
  RxString now = ''.obs;

  static final _format = DateFormat('HH:mm');

  @override
  void dispose() {
    stopClock();
    super.dispose();
  }

  void startClock() {
    if (!_showCurrTime) return;
    if (_clock == null) {
      now.value = _format.format(DateTime.now());
      _clock ??= Timer.periodic(const Duration(seconds: 1), (Timer t) {
        if (!mounted) {
          stopClock();
          return;
        }
        now.value = _format.format(DateTime.now());
      });
    }
  }

  void stopClock() {
    _clock?.cancel();
    _clock = null;
  }

  bool _showCurrTime = false;
  void showCurrTimeIfNeeded(bool isFullScreen) {
    final show = !isPortrait && (isFullScreen || !horizontalScreen);
    if (_showCurrTime == show) return;
    _showCurrTime = show;
    if (!_showCurrTime) {
      stopClock();
      return;
    }
    // Rotation can keep the controls visible without a visibility event.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !plPlayerController.showControls.value ||
          plPlayerController.controlsLock.value) {
        return;
      }
      startClock();
      getBatteryLevelIfNeeded();
    });
  }

  late final _battery = Battery();
  late final RxnInt _batteryLevel = RxnInt();
  late final _showBatteryLevel = Pref.showBatteryLevel;
  void getBatteryLevelIfNeeded() {
    if (!_showCurrTime || !_showBatteryLevel) return;
    EasyThrottle.throttle(
      'getBatteryLevel$hashCode',
      const Duration(seconds: 30),
      () async {
        try {
          _batteryLevel.value = await _battery.batteryLevel;
        } catch (_) {}
      },
    );
  }

  List<Widget>? get timeBatteryWidgets {
    if (_showCurrTime) {
      return [
        if (_showBatteryLevel) ...[
          Obx(
            () {
              final batteryLevel = _batteryLevel.value;
              if (batteryLevel == null) {
                return const SizedBox.shrink();
              }
              return Text(
                '$batteryLevel%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                ),
              );
            },
          ),
          const SizedBox(width: 10),
        ],
        Obx(
          () => Text(
            now.value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
          ),
        ),
      ];
    }
    return null;
  }
}

class HeaderControl extends StatefulWidget {
  const HeaderControl({
    required this.isPortrait,
    required this.controller,
    required this.videoDetailCtr,
    required this.heroTag,
    super.key,
  });

  final bool isPortrait;
  final PlPlayerController controller;
  final VideoDetailController videoDetailCtr;
  final String heroTag;

  @override
  State<HeaderControl> createState() => HeaderControlState();

  static Future<bool> likeDanmaku(VideoDanmaku extra, int cid) async {
    if (!Accounts.main.isLogin) {
      SmartDialog.showToast('请先登录');
      return false;
    }
    final isLike = !extra.isLike;
    final res = await DanmakuHttp.danmakuLike(
      isLike: isLike,
      cid: cid,
      id: extra.id,
    );
    if (res.isSuccess) {
      extra.isLike = isLike;
      if (isLike) {
        extra.like++;
      } else {
        extra.like--;
      }
      SmartDialog.showToast('${isLike ? '' : '取消'}点赞成功');
      return true;
    } else {
      res.toast();
      if (res case Error(:final code)) {
        if (code == 65006) {
          extra.isLike = true;
          return true;
        }
        if (code == 65004) {
          extra.isLike = false;
          return true;
        }
      }
      return false;
    }
  }

  static Future<bool> deleteDanmaku(int id, int cid) async {
    final res = await DanmakuHttp.danmakuRecall(
      cid: cid,
      id: id,
    );
    if (res.isSuccess) {
      SmartDialog.showToast('删除成功');
      return true;
    } else {
      res.toast();
      return false;
    }
  }

  static Future<void> reportDanmaku(
    BuildContext context, {
    required VideoDanmaku extra,
    required PlPlayerController ctr,
  }) {
    if (Accounts.main.isLogin) {
      return autoWrapReportDialog(
        context,
        mid: () => int.parse(extra.mid),
        ReportOptions.danmakuReport,
        withContent: ReportOptions.danmakuReportCheck,
        contentRequired: ReportOptions.danmakuReportCheck,
        (reasonType, reasonDesc, banUid) {
          if (banUid) {
            final filter = ctr.filters;
            if (filter.dmUid.add(extra.mid)) {
              filter.count++;
              GStorage.localCache.put(LocalCacheKey.danmakuFilterRules, filter);
            }
            DanmakuFilterHttp.danmakuFilterAdd(filter: extra.mid, type: 2);
          }
          return DanmakuHttp.danmakuReport(
            reason: reasonType,
            cid: ctr.cid!,
            id: extra.id,
            content: reasonDesc,
          );
        },
      );
    } else {
      return SmartDialog.showToast('请先登录');
    }
  }

  static Future<void> reportLiveDanmaku(
    BuildContext context, {
    required int roomId,
    required String msg,
    required LiveDanmaku extra,
  }) {
    if (Accounts.main.isLogin) {
      return autoWrapReportDialog(
        context,
        ReportOptions.liveDanmakuReport,
        withContent: ReportOptions.liveDanmakuReportCheck,
        contentRequired: ReportOptions.liveDanmakuReportCheck,
        (reasonType, reasonDesc, banUid) {
          // if (banUid) {
          //   final filter = ctr.filters;
          //   if (filter.dmUid.add(extra.mid)) {
          //     filter.count++;
          //     GStorage.localCache.put(
          //       LocalCacheKey.danmakuFilterRules,
          //       filter,
          //     );
          //   }
          //   DanmakuFilterHttp.danmakuFilterAdd(
          //     filter: extra.mid,
          //     type: 2,
          //   );
          // }
          return LiveHttp.liveDmReport(
            roomId: roomId,
            mid: extra.mid,
            msg: msg,
            reason: ReportOptions.liveDanmakuReport['']![reasonType]!,
            reasonId: reasonType,
            dmType: extra.dmType,
            idStr: extra.id,
            ts: extra.ts,
            sign: extra.ct,
          );
        },
      );
    } else {
      return SmartDialog.showToast('请先登录');
    }
  }
}

class HeaderControlState extends State<HeaderControl>
    with HeaderMixin, TimeBatteryMixin {
  @override
  late final PlPlayerController plPlayerController = widget.controller;
  late final VideoDetailController videoDetailCtr = widget.videoDetailCtr;
  late final PlayUrlModel videoInfo = videoDetailCtr.data;
  static const TextStyle subTitleStyle = TextStyle(fontSize: 12);
  static const TextStyle titleStyle = TextStyle(fontSize: 14);

  String get heroTag => widget.heroTag;
  late final UgcIntroController ugcIntroController;
  late final PgcIntroController pgcIntroController;
  late final LocalIntroController localIntroController;
  late CommonIntroController introController = isFileSource
      ? localIntroController
      : videoDetailCtr.isUgc
      ? ugcIntroController
      : pgcIntroController;

  @override
  bool get isPortrait => widget.isPortrait;
  @override
  late final horizontalScreen = videoDetailCtr.horizontalScreen;

  Box setting = GStorage.setting;

  @override
  void initState() {
    super.initState();
    if (isFileSource) {
      introController = Get.find<LocalIntroController>(tag: heroTag);
    } else if (videoDetailCtr.isUgc) {
      introController = Get.find<UgcIntroController>(tag: heroTag);
    } else {
      introController = Get.find<PgcIntroController>(tag: heroTag);
    }
  }

  /// 设置面板
  void showSettingSheet() {
    showBottomSheet(
      (context, setState) {
        MxConfigScope.watch(context, .player);
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final labelStyle = theme.textTheme.bodyMedium!;
        final iconColor = colors.onSurfaceVariant;

        Widget tile({
          required IconData icon,
          required String title,
          Widget? subtitle,
          Color? accent,
          required VoidCallback onTap,
        }) => ListTile(
          minTileHeight: WeekoStyle.minActionHeight,
          minLeadingWidth: 24,
          horizontalTitleGap: 12,
          leading: Icon(icon, size: 20, color: accent ?? iconColor),
          title: Text(
            title,
            style: accent == null
                ? labelStyle
                : labelStyle.copyWith(color: accent),
          ),
          subtitle: subtitle,
          onTap: onTap,
        );

        final actions = <FullscreenQuickAction, Widget>{
          if (PlatformUtils.isDesktop)
            .rotateLeft: ActionIconItem(
              tooltip: '向左旋转',
              onTap: () =>
                  videoDetailCtr.rotate = videoDetailCtr.calcRotate(-90),
              iconData: Icons.rotate_left,
            ),
          if (PlatformUtils.isDesktop)
            .rotateRight: ActionIconItem(
              tooltip: '向右旋转',
              onTap: () =>
                  videoDetailCtr.rotate = videoDetailCtr.calcRotate(90),
              iconData: Icons.rotate_right,
            ),
          .flipX: Obx(
            () => ActionRowLineItem(
              text: " 左右翻转 ",
              iconData: Icons.flip,
              onTap: plPlayerController.flipX.toggle,
              selectStatus: plPlayerController.flipX.value,
            ),
          ),
          .flipY: Obx(
            () => ActionRowLineItem(
              text: " 上下翻转 ",
              iconData: CustomIcons.flip_rotate_90,
              onTap: plPlayerController.flipY.toggle,
              selectStatus: plPlayerController.flipY.value,
            ),
          ),
          .listen: Obx(() {
            final listening = videoDetailCtr.onlyPlayAudio.value;
            if (!listening &&
                plPlayerController.dataSource.audioSource?.isNotEmpty != true) {
              return const SizedBox.shrink();
            }
            return ActionRowLineItem(
              iconData: Icons.headphones,
              onTap: videoDetailCtr.toggleListening,
              text: ' 听视频 ',
              selectStatus: listening,
            );
          }),
          if (PlatformUtils.isMobile)
            .background: Obx(
              () => ActionRowLineItem(
                iconData: Icons.play_circle_outline,
                onTap: plPlayerController.setContinuePlayInBackground,
                text: " 后台播放 ",
                selectStatus: plPlayerController.continuePlayInBackground.value,
              ),
            ),
        };
        final quickActions = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 10,
            children: isFullScreen
                ? [
                    for (final action in FullscreenPanelConfig.quick.visible(
                      actions.keys,
                    ))
                      actions[action]!,
                  ]
                : actions.values.toList(),
          ),
        );

        return WeekoSheetSurface(
          isolateContentRepaint: true,
          child: WeekoRowStyle(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                WeekoStyle.pageInset,
                4,
                WeekoStyle.pageInset,
                20,
              ),
              children: [
                quickActions,
                const SizedBox(height: 16),
                WeekoSection(
                  title: '视频操作',
                  child: Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      tile(
                        icon: Icons.watch_later_outlined,
                        title: '添加至「稍后再看」',
                        onTap: () {
                          Get.back();
                          introController.viewLater();
                        },
                      ),
                      if (!isFileSource)
                        tile(
                          icon: MdiIcons.folderDownloadOutline,
                          title: '离线缓存',
                          onTap: () {
                            Get.back();
                            videoDetailCtr.onDownload(this.context);
                          },
                        ),
                      if (videoDetailCtr.epId == null)
                        tile(
                          icon: Icons.note_alt_outlined,
                          title: '查看笔记',
                          onTap: () {
                            Get.back();
                            videoDetailCtr.showNoteList(context);
                          },
                        ),
                      if (widget.videoDetailCtr.cover.value.isNotEmpty)
                        tile(
                          icon: Icons.image_outlined,
                          title: '保存封面',
                          onTap: () {
                            Get.back();
                            ImageUtils.downloadImg([
                              widget.videoDetailCtr.cover.value,
                            ]);
                          },
                        ),
                      tile(
                        icon: Icons.hourglass_top_outlined,
                        title: '定时关闭',
                        subtitle: shutdownTimerService.isActive
                            ? ShutdownPanel(
                                buildCountdownText: (text) =>
                                    Text(text == null ? '已结束' : '剩余 $text'),
                                builder: (
                                  context,
                                  countdown,
                                  onCountdown,
                                  setState,
                                ) => countdown,
                              )
                            : null,
                        onTap: () {
                          Get.back();
                          shutdownTimerService.showScheduleExitDialog(
                            this.context,
                            isFullScreen: isFullScreen,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                WeekoSection(
                  title: '画质与播放',
                  child: Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      if (isFullScreen)
                        tile(
                          icon: Icons.tune,
                          title: '自定义全屏控件',
                          onTap: () async {
                            final playerContext = this.context;
                            Get.back();
                            await showFullscreenPanel(
                              playerContext,
                              inPlayer: true,
                            );
                            if (mounted &&
                                plPlayerController.isFullScreen.value) {
                              plPlayerController.controls = true;
                            }
                          },
                        ),
                      if (!isFileSource) ...[
                        tile(
                          icon: Icons.play_circle_outline,
                          title: '选择画质',
                          subtitle: Text(
                            '当前画质 ${videoDetailCtr.currentVideoQa.value?.desc}',
                          ),
                          onTap: () {
                            Get.back();
                            showSetVideoQa();
                          },
                        ),
                        if (videoDetailCtr.currentAudioQa != null)
                          tile(
                            icon: Icons.album_outlined,
                            title: '选择音质',
                            subtitle: Text(
                              '当前音质 ${videoDetailCtr.currentAudioQa!.desc}',
                            ),
                            onTap: () {
                              Get.back();
                              showSetAudioQa();
                            },
                          ),
                        tile(
                          icon: Icons.av_timer_outlined,
                          title: '解码格式',
                          subtitle: Text(
                            '当前解码格式 ${videoDetailCtr.currentDecodeFormats.description}',
                          ),
                          onTap: () {
                            Get.back();
                            showSetDecodeFormats();
                          },
                        ),
                      ],
                      PopupListTile<SuperResolutionType>(
                        leading: Icon(
                          Icons.stay_current_landscape_outlined,
                          size: 20,
                          color: iconColor,
                        ),
                        title: const Text('超分辨率'),
                        titleStyle: labelStyle,
                        descStyle: theme.textTheme.bodySmall,
                        value: () {
                          final value =
                              plPlayerController.superResolutionType.value;
                          return (value, value.label);
                        },
                        itemBuilder: (_) =>
                            enumItemBuilder(SuperResolutionType.values),
                        onSelected: (value, setState) {
                          plPlayerController.setShader(value);
                          setState();
                        },
                      ),
                      PopupListTile(
                        leading: Icon(Icons.repeat, size: 20, color: iconColor),
                        title: const Text('播放顺序'),
                        titleStyle: labelStyle,
                        descStyle: theme.textTheme.bodySmall,
                        value: () {
                          final value = plPlayerController.playRepeat;
                          return (value, value.label);
                        },
                        itemBuilder: (_) => enumItemBuilder(PlayRepeat.values),
                        onSelected: (value, setState) {
                          plPlayerController.setPlayRepeat(value);
                          setState();
                        },
                      ),
                      if (PlatformUtils.isMobile)
                        if (plPlayerController.videoPlayerController
                            case final player?)
                          Builder(
                            builder: (context) => tile(
                              icon: Icons.volume_up,
                              title: '播放器音量',
                              subtitle: Text(
                                '当前: ${Pref.playerVolume.toStringAsFixed(0)}%',
                              ),
                              onTap: () => showPlayerVolumeDialog(
                                context,
                                () => (context as Element).markNeedsBuild(),
                                onChanged: player.setVolume,
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                WeekoSection(
                  title: '弹幕与字幕',
                  child: Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      tile(
                        icon: CustomIcons.dm_settings,
                        title: '弹幕设置',
                        onTap: () {
                          Get.back();
                          showSetDanmaku();
                        },
                      ),
                      tile(
                        icon: CustomIcons.dm_on,
                        title: '弹幕列表',
                        onTap: () {
                          Get.back();
                          showDanmakuPool();
                        },
                      ),
                      tile(
                        icon: Icons.subtitles_outlined,
                        title: '字幕时间微调',
                        onTap: () {
                          Get.back();
                          showSubtitleTimingDialog(this.context, player: true);
                        },
                      ),
                      tile(
                        icon: Icons.subtitles_outlined,
                        title: '字幕设置',
                        onTap: () {
                          Get.back();
                          showSetSubtitle();
                        },
                      ),
                      tile(
                        icon: Icons.file_open_outlined,
                        title: '加载字幕',
                        onTap: () async {
                          Get.back();
                          try {
                            final result = await FilePicker.pickFile(
                              type: .custom,
                              allowedExtensions: SubtitleUtils.exts,
                            );
                            if (result != null) {
                              final file = result.xFile;
                              final path = file.path;
                              final name = file.name;
                              final data = await videoDetailCtr
                                  .loadFileSubtitle(
                                    path: path,
                                    fileName: name,
                                  );
                              if (data == null || videoDetailCtr.isClosed) {
                                return;
                              }
                              final length = videoDetailCtr.subtitles.length;
                              videoDetailCtr.vttSubtitles[length] = data;
                              videoDetailCtr.subtitles.add(
                                Subtitle(
                                  id: null,
                                  lan: 'local',
                                  lanDoc: name.split('.').firstOrNull ?? name,
                                ),
                              );
                              await videoDetailCtr.setSubtitle(length + 1);
                            }
                          } catch (e) {
                            SmartDialog.showToast('加载失败: $e');
                          }
                        },
                      ),
                      if (!videoDetailCtr.isFileSource &&
                          videoDetailCtr.subtitles.isNotEmpty)
                        tile(
                          icon: Icons.download_outlined,
                          title: '保存字幕',
                          onTap: () {
                            Get.back();
                            onExportSubtitle();
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                WeekoSection(
                  title: '网络与诊断',
                  child: Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      if (!isFileSource) ...[
                        tile(
                          icon: MdiIcons.cloudPlusOutline,
                          title: 'CDN 设置',
                          subtitle: Text(
                            '当前：${VideoUtils.cdnService.desc}，无法播放请切换',
                          ),
                          onTap: () async {
                            Get.back();
                            final result = await showDialog<CDNService>(
                              context: context,
                              builder: (context) => CdnSelectDialog(
                                sample: videoInfo.dash?.video?.firstOrNull,
                              ),
                            );
                            if (result != null) {
                              GStorage.putSetting(
                                SettingBoxKey.CDNService,
                                result.name,
                              );
                              SmartDialog.showToast(
                                '已设置为 ${result.desc}，正在重载视频',
                              );
                              videoDetailCtr.queryVideoUrl(fromReset: true);
                            }
                          },
                        ),
                        tile(
                          icon: Icons.refresh_outlined,
                          title: '重载视频',
                          onTap: () {
                            Get.back();
                            videoDetailCtr.queryVideoUrl(fromReset: true);
                          },
                        ),
                        tile(
                          icon: Icons.link,
                          title: '播放地址',
                          onTap: () {
                            Get.back();
                            videoDetailCtr.editPlayUrl();
                          },
                        ),
                      ],
                      if (plPlayerController.videoPlayerController
                          case final player?)
                        tile(
                          icon: Icons.info_outline,
                          title: '播放信息',
                          onTap: () => showPlayerInfo(context, player: player),
                        ),
                      tile(
                        icon: Icons.error_outline,
                        title: '举报',
                        accent: colors.error,
                        onTap: () {
                          if (!Accounts.main.isLogin) {
                            SmartDialog.showToast('账号未登录');
                            return;
                          }
                          Get.back();
                          PageUtils.reportVideo(videoDetailCtr.aid);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static void showPlayerInfo(
    BuildContext context, {
    required NativePlayer player,
  }) {
    final hwdec = player.getProperty('hwdec-current');
    final volume = player.getProperty('volume');
    showDialog(
      context: context,
      builder: (dialogContext) {
        final state = player.state;
        return WeekoDialog(
          title: const Text('播放信息'),
          contentPadding: const EdgeInsets.only(top: 12, bottom: 8),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: SingleChildScrollView(
              child: ListTileTheme(
                contentPadding: WeekoStyle.rowPadding,
                child: Column(
                  mainAxisSize: .min,
                  children: [
                    ListTile(
                      dense: true,
                      title: const Text("Resolution"),
                      subtitle: Text('${state.width}x${state.height}'),
                      onTap: () => Utils.copyText(
                        'Resolution\n${state.width}x${state.height}',
                      ),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("VideoParams"),
                      subtitle: Text(state.videoParams.toString()),
                      onTap: () =>
                          Utils.copyText('VideoParams\n${state.videoParams}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("AudioParams"),
                      subtitle: Text(state.audioParams.toString()),
                      onTap: () =>
                          Utils.copyText('AudioParams\n${state.audioParams}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("Media"),
                      subtitle: Text(state.playlist.toString()),
                      onTap: () => Utils.copyText('Media\n${state.playlist}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("AudioTrack"),
                      subtitle: Text(state.track.audio.toString()),
                      onTap: () =>
                          Utils.copyText('AudioTrack\n${state.track.audio}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("VideoTrack"),
                      subtitle: Text(state.track.video.toString()),
                      onTap: () =>
                          Utils.copyText('VideoTrack\n${state.track.video}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("rate"),
                      subtitle: Text(state.rate.toString()),
                      onTap: () => Utils.copyText('rate\n${state.rate}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("Volume"),
                      subtitle: Text(volume),
                      onTap: () => Utils.copyText('Volume\n$volume'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text('hwdec'),
                      subtitle: Text(hwdec),
                      onTap: () => Utils.copyText('hwdec\n$hwdec'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: WeekoActionRow(
            onCancel: () => Navigator.of(dialogContext).pop(),
            cancelLabel: '关闭',
          ),
        );
      },
    );
  }

  /// 选择画质
  void showSetVideoQa() {
    if (videoInfo.dash == null) {
      SmartDialog.showToast('当前视频不支持选择画质');
      return;
    }
    final VideoQuality? currentVideoQa = videoDetailCtr.currentVideoQa.value;
    if (currentVideoQa == null) return;

    final List<FormatItem> videoFormat = videoInfo.supportFormats!;
    final availableQa = videoInfo.dash!.video!.availableVideoQualities;

    showBottomSheet(
      (context, setState) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        return WeekoSheetSurface(
          child: Column(
            children: [
              WeekoSheetHeader(
                title: '选择画质',
                infoIcon: true,
                onTitleTap: () => SmartDialog.showToast(
                  '标灰画质需要bilibili会员（已是会员？请关闭无痕模式）；4k和杜比视界播放效果可能不佳',
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    WeekoStyle.pageInset,
                    4,
                    WeekoStyle.pageInset,
                    20,
                  ),
                  children: [
                    WeekoCard(
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          for (final item in videoFormat)
                            Builder(
                              builder: (context) {
                                final isCurr =
                                    currentVideoQa.code == item.quality;
                                return ListTile(
                                  minTileHeight: WeekoStyle.minActionHeight,
                                  selected: isCurr,
                                  selectedTileColor: WeekoStyle.accentFill(
                                    colors,
                                  ),
                                  enabled: availableQa.contains(item.quality),
                                  contentPadding: WeekoStyle.rowPadding,
                                  title: Text(item.newDesc!),
                                  trailing: isCurr
                                      ? Icon(
                                          Icons.done,
                                          size: 20,
                                          color: colors.primary,
                                        )
                                      : Text(
                                          item.format!,
                                          style: subTitleStyle.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                  onTap: () async {
                                    if (isCurr) return;
                                    Get.back();
                                    final int quality = item.quality!;
                                    final newQa = VideoQuality.fromCode(
                                      quality,
                                    );
                                    videoDetailCtr
                                      ..plPlayerController.cacheVideoQa =
                                          newQa.code
                                      ..currentVideoQa.value = newQa
                                      ..updatePlayer();

                                    SmartDialog.showToast(
                                      "画质已变为：${newQa.desc}",
                                    );

                                    // update
                                    if (!plPlayerController.tempPlayerConf) {
                                      setting.put(
                                        await ConnectivityUtils.isWiFi
                                            ? SettingBoxKey.defaultVideoQa
                                            : SettingBoxKey
                                                  .defaultVideoQaCellular,
                                        quality,
                                      );
                                    }
                                  },
                                );
                              },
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
    );
  }

  /// 选择音质
  void showSetAudioQa() {
    final AudioQuality currentAudioQa = videoDetailCtr.currentAudioQa!;
    final List<AudioItem> audio = videoInfo.dash!.audio!;
    showBottomSheet(
      (context, setState) {
        final colors = ColorScheme.of(context);
        return WeekoSheetSurface(
          child: Column(
            children: [
              const WeekoSheetHeader(title: '选择音质'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    WeekoStyle.pageInset,
                    4,
                    WeekoStyle.pageInset,
                    20,
                  ),
                  children: [
                    WeekoCard(
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          for (final item in audio)
                            Builder(
                              builder: (context) {
                                final isCurr = currentAudioQa.code == item.id;
                                return ListTile(
                                  minTileHeight: WeekoStyle.minActionHeight,
                                  selected: isCurr,
                                  selectedTileColor: WeekoStyle.accentFill(
                                    colors,
                                  ),
                                  contentPadding: WeekoStyle.rowPadding,
                                  title: Text(item.quality),
                                  subtitle: Text(
                                    item.codecs!,
                                    style: subTitleStyle.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  trailing: isCurr
                                      ? Icon(
                                          Icons.done,
                                          size: 20,
                                          color: colors.primary,
                                        )
                                      : null,
                                  onTap: () async {
                                    if (isCurr) return;
                                    Get.back();
                                    final int quality = item.id;
                                    final newQa = AudioQuality.fromCode(
                                      quality,
                                    );
                                    videoDetailCtr
                                      ..plPlayerController.cacheAudioQa =
                                          newQa.code
                                      ..currentAudioQa = newQa
                                      ..updatePlayer();

                                    SmartDialog.showToast(
                                      "音质已变为：${newQa.desc}",
                                    );

                                    // update
                                    if (!plPlayerController.tempPlayerConf) {
                                      setting.put(
                                        await ConnectivityUtils.isWiFi
                                            ? SettingBoxKey.defaultAudioQa
                                            : SettingBoxKey
                                                  .defaultAudioQaCellular,
                                        quality,
                                      );
                                    }
                                  },
                                );
                              },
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
    );
  }

  // 选择解码格式
  void showSetDecodeFormats() {
    final firstCode = videoDetailCtr.firstVideo.quality.code;
    // 当前视频可用的解码格式
    final videoFormat = videoInfo.supportFormats!;

    final list = videoFormat.firstWhere((e) => e.quality == firstCode).codecs;
    if (list == null) {
      SmartDialog.showToast('当前视频不支持选择解码格式');
      return;
    }

    // 当前选中的解码格式
    final curCodecs = videoDetailCtr.currentDecodeFormats.codes;
    showBottomSheet(
      (context, setState) {
        final colors = ColorScheme.of(context);
        return WeekoSheetSurface(
          child: Column(
            children: [
              const WeekoSheetHeader(title: '选择解码格式'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    WeekoStyle.pageInset,
                    4,
                    WeekoStyle.pageInset,
                    20,
                  ),
                  children: [
                    WeekoCard(
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          for (final item in list)
                            Builder(
                              builder: (context) {
                                final format = VideoDecodeFormatType.fromString(
                                  item,
                                );
                                final isCurr = curCodecs.any(item.startsWith);
                                return ListTile(
                                  minTileHeight: WeekoStyle.minActionHeight,
                                  selected: isCurr,
                                  selectedTileColor: WeekoStyle.accentFill(
                                    colors,
                                  ),
                                  contentPadding: WeekoStyle.rowPadding,
                                  title: Text(format.description),
                                  subtitle: Text(
                                    item,
                                    style: subTitleStyle.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  trailing: isCurr
                                      ? Icon(
                                          Icons.done,
                                          size: 20,
                                          color: colors.primary,
                                        )
                                      : null,
                                  onTap: () {
                                    if (isCurr) return;
                                    Get.back();
                                    videoDetailCtr
                                      ..currentDecodeFormats = format
                                      ..updatePlayer();
                                    SmartDialog.showToast(
                                      "解码已变为：${format.name}",
                                    );
                                  },
                                );
                              },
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
    );
  }

  void onExportSubtitle() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        SubtitleFormat format = .vtt;
        final subtitles = videoDetailCtr.subtitles;
        final secondary = ColorScheme.of(dialogContext).secondary;
        return WeekoDialog(
          contentPadding: const EdgeInsets.only(top: 12, bottom: 12),
          title: Row(
            children: [
              const Expanded(child: Text('保存字幕')),
              const Text('格式: ', style: TextStyle(fontSize: 14)),
              Builder(
                builder: (context) => PopupMenuButton<SubtitleFormat>(
                  tooltip: '',
                  initialValue: format,
                  onSelected: (value) {
                    format = value;
                    (context as Element).markNeedsBuild();
                  },
                  itemBuilder: (_) => SubtitleFormat.values
                      .map(
                        (e) => PopupMenuItem(
                          value: e,
                          height: 35,
                          child: Text(e.label),
                        ),
                      )
                      .toList(),
                  child: Padding(
                    padding: const .symmetric(horizontal: 2, vertical: 5),
                    child: Text.rich(
                      style: .new(fontSize: 14, color: secondary),
                      TextSpan(
                        children: [
                          TextSpan(text: format.label),
                          WidgetSpan(
                            alignment: .middle,
                            child: Icon(
                              size: 14,
                              MdiIcons.unfoldMoreHorizontal,
                              color: secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: List.generate(subtitles.length, (i) {
                  final item = subtitles[i];
                  return DialogOption(
                    onPressed: () async {
                      Navigator.of(dialogContext).pop();
                      final url = item.subtitleUrl;
                      if (url == null || url.isEmpty) return;
                      try {
                        final Uint8List bytes;
                        switch (format) {
                          case .vtt || .srt:
                            var subtitle = format == .vtt
                                ? videoDetailCtr.vttSubtitles[i]?.id
                                : null;
                            if (subtitle == null) {
                              final res = await VideoHttp.getSubtitles(
                                url,
                                format: format,
                              );
                              if (res == null) return;
                              subtitle = res;
                              if (format == .vtt) {
                                videoDetailCtr.vttSubtitles[i] = (
                                  isData: true,
                                  id: res,
                                );
                              }
                            }
                            bytes = utf8.encode(subtitle);
                          case .json:
                            final res = await SubtitleUtils.getSubtitle(url);
                            if (res == null) return;
                            bytes = res;
                        }
                        final videoDetail = introController.videoDetail.value;
                        final name =
                            '${videoDetail.title}-${videoDetail.owner?.name}(${videoDetail.owner?.mid})-${videoDetailCtr.bvid}-${videoDetailCtr.cid.value}-${item.lanDoc}.${format.name}'
                                .replaceAll(
                                  Platform.isWindows
                                      ? RegExp(r'[<>:/\\|?*"]')
                                      : '/',
                                  '_',
                                );
                        // Reserved characters may not be used in file names. See: https://docs.microsoft.com/en-us/windows/win32/fileio/naming-a-file#naming-conventions
                        StorageUtils.saveBytes2File(name: name, bytes: bytes);
                      } catch (e, s) {
                        Utils.reportError(e, s);
                        SmartDialog.showToast(e.toString());
                      }
                    },
                    child: Text(item.lanDoc ?? item.lan),
                  );
                }),
              ),
            ),
          ),
          actions: WeekoActionRow(
            onCancel: () => Navigator.of(dialogContext).pop(),
          ),
        );
      },
    );
  }

  double get subtitleFontScale => plPlayerController.subtitleFontScale;
  double get subtitleFontScaleFS => plPlayerController.subtitleFontScaleFS;
  int get subtitlePaddingH => plPlayerController.subtitlePaddingH;
  int get subtitlePaddingB => plPlayerController.subtitlePaddingB;
  double get subtitleBgOpacity => plPlayerController.subtitleBgOpacity;
  double get subtitleStrokeWidth => plPlayerController.subtitleStrokeWidth;
  int get subtitleFontWeight => plPlayerController.subtitleFontWeight;

  /// 字幕设置
  void showSetSubtitle() {
    showBottomSheet(
      padding: () => isFullScreen ? const .only(bottom: 70) : .zero,
      (context, setState) {
        void updateStrokeWidth(double val) {
          plPlayerController
            ..subtitleStrokeWidth = val.toPrecision(1)
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateOpacity(double val) {
          plPlayerController
            ..subtitleBgOpacity = val.toPrecision(2)
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateBottomPadding(double val) {
          plPlayerController
            ..subtitlePaddingB = val.round()
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateHorizontalPadding(double val) {
          plPlayerController
            ..subtitlePaddingH = val.round()
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateFontScaleFS(double val) {
          plPlayerController
            ..subtitleFontScaleFS = val.toPrecision(2)
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateFontScale(double val) {
          plPlayerController
            ..subtitleFontScale = val.toPrecision(2)
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateFontWeight(double val) {
          plPlayerController
            ..subtitleFontWeight = val.round()
            ..updateSubtitleStyle();
          setState(() {});
        }

        return WeekoSheetSurface(
          child: Column(
            children: [
              const WeekoSheetHeader(title: '字幕设置'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    WeekoStyle.pageInset,
                    4,
                    WeekoStyle.pageInset,
                    20,
                  ),
                  children: [
                    WeekoSection(
                      title: '字体与样式',
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          WeekoSliderTile(
                            label: '字体大小',
                            valueText: '${(subtitleFontScale * 100).round()}%',
                            value: subtitleFontScale,
                            min: 0.5,
                            max: 2.5,
                            divisions: 200,
                            sliderLabel:
                                '${(subtitleFontScale * 100).round()}%',
                            inputScale: 100,
                            inputDecimals: 0,
                            inputSuffix: '%',
                            onChanged: updateFontScale,
                            resetTooltip: '默认值: 100%',
                            onReset: () => updateFontScale(1.0),
                          ),
                          WeekoSliderTile(
                            label: '全屏字体大小',
                            valueText:
                                '${(subtitleFontScaleFS * 100).round()}%',
                            value: subtitleFontScaleFS,
                            min: 0.5,
                            max: 2.5,
                            divisions: 200,
                            sliderLabel:
                                '${(subtitleFontScaleFS * 100).round()}%',
                            inputScale: 100,
                            inputDecimals: 0,
                            inputSuffix: '%',
                            onChanged: updateFontScaleFS,
                            resetTooltip: '默认值: 150%',
                            onReset: () => updateFontScaleFS(1.5),
                          ),
                          WeekoSliderTile(
                            label: '字体粗细（可能无法精确调节）',
                            valueText: '${subtitleFontWeight + 1}',
                            value: subtitleFontWeight.toDouble(),
                            min: 0,
                            max: 8,
                            divisions: 8,
                            sliderLabel: '${subtitleFontWeight + 1}',
                            inputOffset: 1,
                            inputDecimals: 0,
                            onChanged: updateFontWeight,
                            resetTooltip: '默认值: 6',
                            onReset: () => updateFontWeight(5),
                          ),
                          WeekoSliderTile(
                            label: '描边粗细',
                            valueText: '$subtitleStrokeWidth',
                            value: subtitleStrokeWidth,
                            min: 0,
                            max: 5,
                            divisions: 10,
                            sliderLabel: '$subtitleStrokeWidth',
                            inputDecimals: 1,
                            onChanged: updateStrokeWidth,
                            resetTooltip: '默认值: 2.0',
                            onReset: () => updateStrokeWidth(2.0),
                          ),
                          WeekoSliderTile(
                            label: '背景不透明度',
                            valueText: '${(subtitleBgOpacity * 100).round()}%',
                            value: subtitleBgOpacity,
                            min: 0,
                            max: 1,
                            divisions: 100,
                            sliderLabel:
                                '${(subtitleBgOpacity * 100).round()}%',
                            inputScale: 100,
                            inputDecimals: 0,
                            inputSuffix: '%',
                            onChanged: updateOpacity,
                            resetTooltip: '默认值: 67%',
                            onReset: () => updateOpacity(0.67),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    WeekoSection(
                      title: '位置边距',
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          WeekoSliderTile(
                            label: '左右边距',
                            valueText: '$subtitlePaddingH',
                            value: subtitlePaddingH.toDouble(),
                            min: 0,
                            max: 100,
                            divisions: 100,
                            sliderLabel: '$subtitlePaddingH',
                            inputDecimals: 0,
                            onChanged: updateHorizontalPadding,
                            resetTooltip: '默认值: 24',
                            onReset: () => updateHorizontalPadding(24),
                          ),
                          WeekoSliderTile(
                            label: '底部边距',
                            valueText: '$subtitlePaddingB',
                            value: subtitlePaddingB.toDouble(),
                            min: 0,
                            max: 200,
                            divisions: 200,
                            sliderLabel: '$subtitlePaddingB',
                            inputDecimals: 0,
                            onChanged: updateBottomPadding,
                            resetTooltip: '默认值: 24',
                            onReset: () => updateBottomPadding(24),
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
    )?.whenComplete(plPlayerController.putSubtitleSettings);
  }

  void showDanmakuPool() {
    final ctr = plPlayerController.danmakuController;
    if (ctr == null) return;
    showBottomSheet((context, setState) {
      return WeekoSheetSurface(
        child: Column(
          children: [
            WeekoSheetHeader(
              title: '弹幕列表',
              trailing: iconButton(
                onPressed: () => setState(() {}),
                icon: const Icon(Icons.refresh),
              ),
            ),
            Expanded(
              child: Material(
                type: .transparency,
                child: CustomScrollView(
                  slivers: [
                    ?_buildDanmakuList(ctr.staticDanmaku.nonNulls.toList()),
                    ?_buildDanmakuList(
                      ctr.scrollDanmaku.expand((e) => e).toList(),
                    ),
                    ?_buildDanmakuList(ctr.specialDanmaku.toList()),
                    const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget? _buildDanmakuList(List<DanmakuItem<DanmakuExtra>> list) {
    if (list.isEmpty) return null;

    return SliverList.builder(
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        final extra = item.content.extra! as VideoDanmaku;
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          onLongPress: () => Utils.copyText(item.content.text),
          title: Text(
            item.content.text,
            style: const TextStyle(fontSize: 14),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (context) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    iconButton(
                      onPressed: () async {
                        if (await HeaderControl.likeDanmaku(
                              extra,
                              plPlayerController.cid!,
                            ) &&
                            context.mounted) {
                          (context as Element).markNeedsBuild();
                        }
                      },
                      icon: extra.isLike
                          ? const Icon(CustomIcons.player_dm_tip_like_solid)
                          : const Icon(CustomIcons.player_dm_tip_like),
                    ),
                    if (extra.like > 0)
                      Positioned(
                        left: 24.5,
                        top: 1.5,
                        child: Text(
                          extra.like.toString(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0,
                            // fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (item.content.selfSend)
                iconButton(
                  onPressed: () => HeaderControl.deleteDanmaku(
                    extra.id,
                    plPlayerController.cid!,
                  ).then((_) => item.expired = true),
                  icon: const Icon(CustomIcons.player_dm_tip_recall),
                )
              else
                iconButton(
                  onPressed: () => HeaderControl.reportDanmaku(
                    context,
                    extra: extra,
                    ctr: plPlayerController,
                  ),
                  icon: const Icon(CustomIcons.player_dm_tip_back),
                ),
            ],
          ),
        );
      },
    );
  }

  late final isFileSource = videoDetailCtr.isFileSource;

  static const btnWidth = 42.0;
  static const btnHeight = 34.0;
  static const btnStyle = ButtonStyle(padding: WidgetStatePropertyAll(.zero));

  @override
  Widget build(BuildContext context) {
    final isFullScreen = this.isFullScreen;
    final isFSOrPip = isFullScreen || plPlayerController.isDesktopPip;
    final showFSActionItem =
        !isFileSource && plPlayerController.showFSActionItem && isFSOrPip;
    showCurrTimeIfNeeded(isFullScreen);

    Widget? title;
    if (introController.videoDetail.value.title != null &&
        (isFullScreen ||
            ((!horizontalScreen || plPlayerController.isDesktopPip) &&
                !isPortrait))) {
      title = Padding(
        key: titleKey,
        padding: isPortrait
            ? EdgeInsets.zero
            : const EdgeInsets.only(right: 10),
        child: Obx(
          () {
            final videoDetail = introController.videoDetail.value;
            final String title;
            if (isFileSource || videoDetail.videos == 1) {
              title = videoDetail.title!;
            } else {
              title =
                  videoDetail.pages
                      ?.firstWhereOrNull(
                        (e) => e.cid == videoDetailCtr.cid.value,
                      )
                      ?.part ??
                  videoDetail.title!;
            }
            return MarqueeText(
              title,
              spacing: 30,
              velocity: 30,
              strutStyle: const StrutStyle(fontSize: 16, leading: 0),
              style: const TextStyle(color: Colors.white, fontSize: 16),
              provider: effectiveProvider,
            );
          },
        ),
      );
      if (introController.isShowOnlineTotal) {
        title = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title,
            Obx(
              () => Text(
                '${introController.total.value}人正在看',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        );
      }
    }

    final topControls = FullscreenTopControls.of(context);
    final back = IconButton(
      tooltip: '返回',
      style: btnStyle,
      icon: const Icon(
        FontAwesomeIcons.arrowLeft,
        size: 15,
        color: Colors.white,
      ),
      onPressed: () => plPlayerController.onPopInvokedWithResult(false, null),
    );
    final more = IconButton(
      tooltip: '更多设置',
      style: btnStyle,
      icon: const Icon(Icons.more_vert_outlined, size: 19, color: Colors.white),
      onPressed: showSettingSheet,
    );
    final leftActions = <Widget>[
      if (!plPlayerController.isDesktopPip && (!isFullScreen || !isPortrait))
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: IconButton(
            tooltip: '返回主页',
            style: btnStyle,
            icon: const Icon(
              FontAwesomeIcons.house,
              size: 15,
              color: Colors.white,
            ),
            onPressed: plPlayerController.onCloseAll,
          ),
        ),
    ];
    final rightActions = <Widget>[
      // show current datetime
      if (topControls == null) ...?timeBatteryWidgets,
      if (PlatformUtils.isDesktop && !plPlayerController.isDesktopPip)
        Obx(() {
          final isAlwaysOnTop = plPlayerController.isAlwaysOnTop.value;
          return SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: IconButton(
              style: btnStyle,
              tooltip: '${isAlwaysOnTop ? '取消' : ''}置顶',
              onPressed: () =>
                  plPlayerController.setAlwaysOnTop(!isAlwaysOnTop),
              icon: isAlwaysOnTop
                  ? const Icon(
                      size: 19,
                      Icons.push_pin,
                      color: Colors.white,
                    )
                  : const Icon(
                      size: 19,
                      Icons.push_pin_outlined,
                      color: Colors.white,
                    ),
            ),
          );
        }),
      if (!isFileSource) ...[
        if (!isFSOrPip) ...[
          if (videoDetailCtr.isUgc)
            SizedBox(
              width: btnWidth,
              height: btnHeight,
              child: IconButton(
                tooltip: '听音频',
                style: btnStyle,
                onPressed: videoDetailCtr.toAudioPage,
                icon: const Icon(
                  Icons.headphones_outlined,
                  size: 19,
                  color: Colors.white,
                ),
              ),
            ),
          SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: IconButton(
              tooltip: '投屏',
              style: btnStyle,
              onPressed: videoDetailCtr.onCast,
              icon: const Icon(
                Icons.cast,
                size: 19,
                color: Colors.white,
              ),
            ),
          ),
        ],
        if (kDebugMode || plPlayerController.enableSponsorBlock)
          SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: IconButton(
              tooltip: '提交片段',
              style: btnStyle,
              onPressed: () => videoDetailCtr.onBlock(context),
              icon: const Icon(
                CustomIcons.shield_play_arrow,
                size: 20,
                color: Colors.white,
              ),
            ),
          ),
      ],
      if (plPlayerController.enableBlock)
        Obx(
          () => videoDetailCtr.segmentProgressList.isNotEmpty
              ? SizedBox(
                  width: btnWidth,
                  height: btnHeight,
                  child: IconButton(
                    tooltip: '片段信息',
                    style: btnStyle,
                    onPressed: videoDetailCtr.showSBDetail,
                    icon: const Icon(
                      MdiIcons.advertisements,
                      size: 19,
                      color: Colors.white,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      if (!isPortrait || isFullScreen || PlatformUtils.isDesktop) ...[
        if (!isFullScreen || plPlayerController.isDesktopPip)
          SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: IconButton(
              tooltip: '发弹幕',
              style: btnStyle,
              onPressed: videoDetailCtr.showShootDanmakuSheet,
              icon: const Icon(
                Icons.comment_outlined,
                size: 19,
                color: Colors.white,
              ),
            ),
          ),
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: Obx(
            () {
              final enableShowDanmaku =
                  plPlayerController.enableShowDanmaku.value;
              return IconButton(
                tooltip: "${enableShowDanmaku ? '关闭' : '开启'}弹幕",
                style: btnStyle,
                onPressed: () {
                  final newVal = !enableShowDanmaku;
                  plPlayerController.enableShowDanmaku.value = newVal;
                  if (!plPlayerController.tempPlayerConf) {
                    setting.put(
                      SettingBoxKey.enableShowDanmaku,
                      newVal,
                    );
                  }
                },
                icon: enableShowDanmaku
                    ? const Icon(
                        size: 20,
                        CustomIcons.dm_on,
                        color: Colors.white,
                      )
                    : const Icon(
                        size: 20,
                        CustomIcons.dm_off,
                        color: Colors.white,
                      ),
              );
            },
          ),
        ),
      ],
      SizedBox(
        width: btnWidth,
        height: btnHeight,
        child: IconButton(
          tooltip: '弹幕设置',
          style: btnStyle,
          onPressed: showSetDanmaku,
          icon: const Icon(
            size: 20,
            CustomIcons.dm_settings,
            color: Colors.white,
          ),
        ),
      ),
      if ((Platform.isAndroid && PiliAndroidHelper.isPipAvailable) ||
          (Platform.isIOS && IOSPipHelper.isAvailable) ||
          (PlatformUtils.isDesktop && !isFullScreen))
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: IconButton(
            tooltip: '画中画',
            style: btnStyle,
            onPressed: () {
              if (PlatformUtils.isDesktop) {
                plPlayerController.toggleDesktopPip();
              } else {
                plPlayerController.enterPip();
              }
            },
            icon: const Icon(
              Icons.picture_in_picture_outlined,
              size: 19,
              color: Colors.white,
            ),
          ),
        ),
    ];

    return Padding(
      padding: const .symmetric(vertical: 12),
      child: Column(
        mainAxisSize: .min,
        children: [
          if (topControls case final controls?)
            FullscreenTopBar(
              back: back,
              more: more,
              title: title,
              status: _showCurrTime
                  ? Obx(() => FullscreenDeviceStatus(
                      time: now.value,
                      battery: _showBatteryLevel ? _batteryLevel.value : null,
                    ))
                  : null,
              left: leftActions,
              right: [...controls.right, ...rightActions.reversed],
            )
          else
            PlayerBar(
              left: Row(
                mainAxisSize: .min,
                children: [
                  SizedBox(width: btnWidth, height: btnHeight, child: back),
                  ...leftActions,
                ],
              ),
              right: Row(
                mainAxisSize: .min,
                children: [
                  ...rightActions,
                  SizedBox(width: btnWidth, height: btnHeight, child: more),
                ],
              ),
              title: title,
            ),
          if (showFSActionItem)
            Row(
              mainAxisAlignment: .end,
              crossAxisAlignment: .start,
              children: [
                SizedBox(
                  width: btnWidth,
                  height: btnHeight,
                  child: Obx(
                    () => ActionItem(
                      expand: false,
                      icon: const Icon(
                        FontAwesomeIcons.thumbsUp,
                        color: Colors.white,
                      ),
                      selectIcon: const Icon(FontAwesomeIcons.solidThumbsUp),
                      selectStatus: introController.hasLike.value,
                      semanticsLabel: '点赞',
                      animation: introController.tripleAnimation,
                      onStartTriple: () {
                        plPlayerController.tripling = true;
                        introController.onStartTriple();
                      },
                      onCancelTriple: ([bool isTapUp = false]) {
                        plPlayerController
                          ..tripling = false
                          ..hideTaskControls();
                        introController.onCancelTriple(isTapUp);
                      },
                    ),
                  ),
                ),
                SizedBox(
                  width: btnWidth,
                  height: btnHeight,
                  child: Obx(
                    () => ActionItem(
                      expand: false,
                      animation: introController.tripleAnimation,
                      icon: const Icon(
                        FontAwesomeIcons.b,
                        color: Colors.white,
                      ),
                      selectIcon: const Icon(FontAwesomeIcons.b),
                      onTap: introController.actionCoinVideo,
                      selectStatus: introController.hasCoin,
                      semanticsLabel: '投币',
                    ),
                  ),
                ),
                SizedBox(
                  width: btnWidth,
                  height: btnHeight,
                  child: Obx(
                    () => ActionItem(
                      expand: false,
                      animation: introController.tripleAnimation,
                      icon: const Icon(
                        FontAwesomeIcons.star,
                        color: Colors.white,
                      ),
                      selectIcon: const Icon(FontAwesomeIcons.solidStar),
                      onTap: () => introController.showFavBottomSheet(context),
                      onLongPress: () => introController.showFavBottomSheet(
                        context,
                        isLongPress: true,
                      ),
                      selectStatus: introController.hasFav.value,
                      semanticsLabel: '收藏',
                    ),
                  ),
                ),
                SizedBox(
                  width: btnWidth,
                  height: btnHeight,
                  child: ActionItem(
                    expand: false,
                    icon: const Icon(CustomIcons.download, color: Colors.white),
                    onTap: () => videoDetailCtr.onDownload(context),
                    text: '缓存',
                    semanticsLabel: '缓存',
                  ),
                ),
                SizedBox(
                  width: btnWidth,
                  height: btnHeight,
                  child: ActionItem(
                    expand: false,
                    icon: const Icon(
                      FontAwesomeIcons.shareFromSquare,
                      color: Colors.white,
                    ),
                    onTap: () => introController.actionShareVideo(context),
                    semanticsLabel: '分享',
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
