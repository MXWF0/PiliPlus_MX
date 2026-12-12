import 'dart:async';
import 'dart:convert' show utf8, jsonDecode;
import 'dart:io' show Platform, File, FileSystemException;
import 'dart:math' show min;
import 'dart:ui';

import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/common/widgets/scaffold/mini_scaffold.dart';
import 'package:PiliPlus/grpc/bilibili/app/listener/v1.pbenum.dart'
    show PlaylistSource;
import 'package:PiliPlus/grpc/dm.dart';
import 'package:PiliPlus/http/browser_ua.dart';
import 'package:PiliPlus/http/fav.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/account_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/post_segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models/common/video/video_decode_type.dart';
import 'package:PiliPlus/models/common/video/video_type.dart';
import 'package:PiliPlus/models/video/play/url.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/media_list/media_list.dart';
import 'package:PiliPlus/models_new/pgc/pgc_info_model/result.dart';
import 'package:PiliPlus/models_new/video/video_detail/data.dart';
import 'package:PiliPlus/models_new/video/video_detail/dimension.dart';
import 'package:PiliPlus/models_new/video/video_detail/episode.dart' as ugc;
import 'package:PiliPlus/models_new/video/video_pbp/data.dart';
import 'package:PiliPlus/models_new/video/video_play_info/subtitle.dart';
import 'package:PiliPlus/mx/dlna/dlna_remote_controller.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/player/dual_subtitle.dart';
import 'package:PiliPlus/mx/player/playback_failover.dart';
import 'package:PiliPlus/mx/player/watch_later_sheet.dart';
import 'package:PiliPlus/models_new/video/video_stein_edgeinfo/data.dart';
import 'package:PiliPlus/pages/audio/view.dart';
import 'package:PiliPlus/pages/common/publish/publish_route.dart';
import 'package:PiliPlus/pages/search/widgets/search_text.dart';
import 'package:PiliPlus/pages/sponsor_block/block_mixin.dart';
import 'package:PiliPlus/pages/video/download_panel/view.dart';
import 'package:PiliPlus/pages/video/introduction/pgc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/pages/video/medialist/view.dart';
import 'package:PiliPlus/pages/video/note/view.dart';
import 'package:PiliPlus/pages/video/post_panel/view.dart';
import 'package:PiliPlus/pages/video/send_danmaku/view.dart';
import 'package:PiliPlus/pages/video/widgets/header_control.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_source.dart';
import 'package:PiliPlus/plugin/pl_player/models/heart_beat_type.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/connectivity_utils.dart';
import 'package:PiliPlus/mx/player/tap_playback_prefetch.dart';
import 'package:PiliPlus/mx/player/next_episode_prefetch.dart';
import 'package:PiliPlus/utils/extension/nested_scroll_ext.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/mx/stats/watch_stats_model.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/reply_scheme_helper.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/subtitle_utils.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:collection/collection.dart';
import 'package:dio/dio.dart' show Options;
import 'package:extended_nested_scroll_view/extended_nested_scroll_view.dart'
    show ExtendedNestedScrollViewState;
import 'package:flutter/foundation.dart' show kDebugMode, compute;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_volume_controller/flutter_volume_controller.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart' hide Subtitle;

typedef SubtitleData = ({bool isData, String id});

class VideoDetailController extends GetxController
    with GetTickerProviderStateMixin, BlockMixin {
  /// 路由传参
  late final Map args;
  late final Dimension? routeDimension;
  late String bvid;
  late int aid;
  late final RxInt cid;
  int? epId;
  int? seasonId;
  int? pgcType;
  late final String heroTag;
  late final RxString cover;

  // 视频类型 默认投稿视频
  late final VideoType videoType;
  @override
  late final isUgc = videoType == VideoType.ugc;
  VideoType? _actualVideoType;
  late final ugcIntroCtr = Get.find<UgcIntroController>(tag: heroTag);
  late final pgcIntroCtr = Get.find<PgcIntroController>(tag: heroTag);

  // 页面来源 稍后再看 收藏夹
  late bool isPlayAll;
  late SourceType sourceType;
  late BiliDownloadEntryInfo entry;
  @override
  late bool isFileSource;
  late bool _mediaDesc = false;
  late final RxList<MediaListItemModel> mediaList = <MediaListItemModel>[].obs;
  late final Future<void> _initialMediaListLoad;
  late String watchLaterTitle;

  /// tabs相关配置
  late TabController tabCtr;

  // 请求返回的视频信息
  late PlayUrlModel data;
  TapPlaybackPrefetch? tapPrefetch;
  NextEpisodePrefetch? _nextEpisodePrefetch;
  Future<VideoDetailData?>? _prefetchedEpisodeDetail;
  final RxBool videoState = false.obs;
  final TransformationController videoTransformController =
      TransformationController();
  final RxBool showRestoreScaleBtn = false.obs;

  /// 播放器配置 画质 音质 解码格式
  final Rxn<VideoQuality> currentVideoQa = Rxn<VideoQuality>();
  AudioQuality? currentAudioQa;
  late VideoDecodeFormatType currentDecodeFormats;

  // 是否开始自动播放 存在多p的情况下，第二p需要为true
  final RxBool _autoPlay = Pref.autoPlayEnable.obs;

  final videoPlayerKey = GlobalKey();
  final videoBoundsKey = GlobalKey();
  final childKey = GlobalKey<MiniScaffoldState>();

  VideoDetailController() {
    plPlayerController = PlPlayerController.getInstance(
      onlyPlayAudio: onlyPlayAudio,
    )..brightness.value = -1;
  }

  final onlyPlayAudio = false.obs;
  late final PlPlayerController plPlayerController;
  bool get setSystemBrightness => plPlayerController.setSystemBrightness;
  bool get removeSafeArea => plPlayerController.removeSafeArea;
  double get uiScale => plPlayerController.uiScale;

  late VideoItem firstVideo;
  String? videoUrl;
  String? audioUrl;
  List<PlaybackLine> _backupLines = const [];
  Duration? defaultST;
  Duration? playedTime;
  String playedTimePos(bool hasParams) {
    final pos = playedTime?.inMilliseconds;
    if (pos != null && pos > 0) {
      return '${hasParams ? '&' : '?'}t=${pos / 1000}';
    }
    return '';
  }

  // 亮度
  double? brightness;

  int? _rotate = PlatformUtils.isDesktop ? 0 : null;
  int calcRotate(int value) => (_rotate! + value) % 360;
  set rotate(int value) {
    if (_rotate == value) return;
    final player = plPlayerController.videoPlayerController;
    if (player == null) return;
    _rotate = value;
    player.setProperty('video-rotate', _rotate.toString());
  }

  late final headerCtrKey = GlobalKey<TimeBatteryMixin>();

  Box setting = GStorage.setting;

  // 预设的解码格式
  late List<VideoDecodeFormatType> preferCodecs = Pref.preferCodecs;

  bool get showReply => isFileSource
      ? false
      : isUgc
      ? plPlayerController.showVideoReply
      : plPlayerController.showBangumiReply;

  bool get showRelatedVideo =>
      isFileSource ? false : plPlayerController.showRelatedVideo;

  ScrollController? introScrollCtr;
  ScrollController get effectiveIntroScrollCtr =>
      introScrollCtr ??= ScrollController();

  PlayerStatus? playerStatus;

  late final scrollKey = GlobalKey<ExtendedNestedScrollViewState>();
  late final RxBool isVertical;
  late final RxDouble scrollRatio = 0.0.obs;

  ScrollController? _scrollCtr;
  ScrollController get scrollCtr => _scrollCtr ??= ScrollController();

  late bool isExpanding = false;
  late bool isCollapsing = false;

  late double minVideoHeight;
  late double maxVideoHeight;
  late double videoHeight;
  late double animHeight;

  AnimationController? animController;
  AnimationController get animationController =>
      animController ??= (AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 200),
      )..addListener(_animListener));

  void refreshPage() {
    scrollKey.currentState?.refresh();
  }

  void _animListener() {
    if (animationController.isForwardOrCompleted) {
      _calcAnimHeight();
      refreshPage();
    }
  }

  void _calcAnimHeight() {
    if (isExpanding) {
      animHeight = clampDouble(
        videoHeight * animationController.value,
        kToolbarHeight,
        videoHeight,
      );
    } else if (isCollapsing) {
      animHeight = clampDouble(
        maxVideoHeight -
            (maxVideoHeight - minVideoHeight) * animationController.value,
        minVideoHeight,
        maxVideoHeight,
      );
    }
  }

  void animToTop() {
    scrollKey.currentState?.animToTop();
  }

  bool _needAnimOnDimensionChanged(bool isVertical) {
    if (isFullScreen) {
      if (PlatformUtils.isMobile) {
        plPlayerController.changeOrientation(isVertical: isVertical);
      }
      return false;
    }
    return true;
  }

  @pragma('vm:notify-debugger-on-exception')
  void _setVideoHeight() {
    try {
      var width = firstVideo.width ?? routeDimension?.width;
      var height = firstVideo.height ?? routeDimension?.height;
      if (width == null || height == null) {
        if (isUgc && !isFileSource) {
          final cid = this.cid.value;
          final part = ugcIntroCtr.videoDetail.value.pages?.firstWhereOrNull(
            (e) => e.cid == cid,
          );
          if (part != null) {
            final dimension = part.dimension!;
            width = dimension.width!;
            height = dimension.height!;
          } else {
            return;
          }
        } else {
          return;
        }
      }
      final isVertical = height > width;
      if (_scrollCtr?.hasClients != true) {
        videoHeight = isVertical ? maxVideoHeight : minVideoHeight;
        if (this.isVertical.value != isVertical) {
          this.isVertical.value = isVertical;
          _needAnimOnDimensionChanged(isVertical);
        }
        return;
      }
      if (this.isVertical.value != isVertical) {
        this.isVertical.value = isVertical;
        double videoHeight = isVertical ? maxVideoHeight : minVideoHeight;
        if (this.videoHeight != videoHeight) {
          if (videoHeight > this.videoHeight) {
            // current minVideoHeight
            if (_needAnimOnDimensionChanged(isVertical)) {
              isExpanding = true;
              animationController.forward(
                from: (minVideoHeight - scrollCtr.offset) / maxVideoHeight,
              );
            }
            this.videoHeight = maxVideoHeight;
          } else {
            // current maxVideoHeight
            final currentHeight = (maxVideoHeight - scrollCtr.offset)
                .toPrecision(2);
            double minVideoHeightPrecise = minVideoHeight.toPrecision(2);
            if (currentHeight == minVideoHeightPrecise) {
              this.videoHeight = minVideoHeight;
              if (_needAnimOnDimensionChanged(isVertical)) {
                isExpanding = true;
                animationController.forward(from: 1);
              }
            } else if (currentHeight < minVideoHeightPrecise) {
              // expand
              if (_needAnimOnDimensionChanged(isVertical)) {
                isExpanding = true;
                animationController.forward(
                  from: currentHeight / minVideoHeight,
                );
              }
              this.videoHeight = minVideoHeight;
            } else {
              // collapse
              if (_needAnimOnDimensionChanged(isVertical)) {
                isCollapsing = true;
                animationController.forward(
                  from: scrollCtr.offset / (maxVideoHeight - minVideoHeight),
                );
              }
              this.videoHeight = minVideoHeight;
            }
          }
        }
      } else {
        if (scrollCtr.offset != 0) {
          isExpanding = true;
          animationController.forward(from: 1 - scrollCtr.offset / videoHeight);
        }
      }
    } catch (_) {}
  }

  final isLoginVideo = Accounts.get(AccountType.video).isLogin;

  late final watchProgress = GStorage.watchProgress;
  void cacheLocalProgress() {
    if (plPlayerController.playerStatus.isCompleted) {
      watchProgress.put(cid.value.toString(), entry.totalTimeMilli);
    } else if (playedTime case final playedTime?) {
      watchProgress.put(cid.value.toString(), playedTime.inMilliseconds);
    }
  }

  void _initLocalSkipIfNeeded() {
    if (plPlayerController.enableBlock) {
      resetBlock();
      if (entry.segments case final list? when list.isNotEmpty) {
        handleSBData(list);
      }
    }
  }

  void initFileSource(BiliDownloadEntryInfo entry) {
    this.entry = entry;
    // block
    _initLocalSkipIfNeeded();
    // viewPoint
    if (plPlayerController.showViewPoints) {
      final viewPoints = entry.viewPoints;
      if (viewPoints != null && viewPoints.isNotEmpty) {
        try {
          final duration = (entry.totalTimeMilli / 1000);
          viewPointList.value = viewPoints
              .map((e) => e.toSegment(duration))
              .toList();
        } catch (_) {
          if (kDebugMode) rethrow;
        }
      }
    }
    // subtitle
    final subtitles = entry.subtitles;
    if (subtitles != null && subtitles.isNotEmpty) {
      this.subtitles.assignAll(subtitles);
      vttSubtitlesIndex.value = 0;
    }
    // volume
    volume = entry.volume;
    firstVideo = VideoItem(
      id: entry.preferedVideoQuality,
      quality: VideoQuality.fromCode(entry.preferedVideoQuality),
      width: entry.ep?.width ?? entry.pageData?.width ?? 1,
      height: entry.ep?.height ?? entry.pageData?.height ?? 1,
    );
    if ((args.remove('progress') ?? watchProgress.get(cid.value.toString()))
        case final int progress) {
      if (progress >= entry.totalTimeMilli - 400) {
        defaultST = Duration.zero;
      } else {
        defaultST = Duration(milliseconds: progress);
      }
    } else {
      defaultST = Duration.zero;
    }
    data = PlayUrlModel(timeLength: entry.totalTimeMilli);
    _setVideoHeight();
  }

  @override
  void onInit() {
    super.onInit();
    args = Get.arguments;
    tapPrefetch =
        args.remove(TapPlaybackPrefetch.argument) as TapPlaybackPrefetch?;
    routeDimension = args['dimension'];
    videoType = args['videoType'];
    if (videoType == VideoType.pgc) {
      if (!isLoginVideo) {
        _actualVideoType = VideoType.ugc;
      }
    }

    bvid = args['bvid'];
    aid = args['aid'];
    cid = RxInt(args['cid']);
    epId = args['epId'];
    seasonId = args['seasonId'];
    pgcType = args['pgcType'];
    heroTag = args['heroTag'];
    cover = RxString(args['cover'] ?? '');
    isVertical = RxBool(args['isVertical'] ?? false);

    sourceType = args['sourceType'] ?? SourceType.normal;
    isFileSource = sourceType == SourceType.file;
    isPlayAll = sourceType != SourceType.normal && !isFileSource;
    if (isFileSource) {
      initFileSource(args['entry']);
    } else if (isPlayAll) {
      watchLaterTitle = args['favTitle'];
      _mediaDesc = args['desc'];
      _initialMediaListLoad = getMediaList();
    }

    tabCtr = TabController(
      length: 2,
      vsync: this,
      initialIndex: Pref.defaultShowComment || args.containsKey(rootRpIdKey)
          ? 1
          : 0,
    );
  }

  Future<void> getMediaList({
    bool isReverse = false,
    bool isLoadPrevious = false,
  }) async {
    final count = args['count'];
    if (!isReverse && count != null && mediaList.length >= count) {
      return;
    }
    final res = await UserHttp.getMediaList(
      type: args['mediaType'] ?? sourceType.mediaType,
      bizId: args['mediaId'] ?? -1,
      ps: 20,
      direction: isLoadPrevious ? true : false,
      oid: isReverse
          ? null
          : mediaList.isEmpty
          ? args['isContinuePlaying'] == true
                ? args['oid']
                : null
          : isLoadPrevious
          ? mediaList.first.aid
          : mediaList.last.aid,
      otype: isReverse
          ? null
          : mediaList.isEmpty
          ? null
          : isLoadPrevious
          ? mediaList.first.type
          : mediaList.last.type,
      desc: _mediaDesc,
      sortField: args['sortField'] ?? 1,
      withCurrent: mediaList.isEmpty && args['isContinuePlaying'] == true
          ? true
          : false,
    );
    if (res case Success(:final response)) {
      if (response.mediaList.isNotEmpty) {
        if (isReverse) {
          mediaList.value = response.mediaList;
          for (final item in mediaList) {
            if (item.cid != null) {
              try {
                ugcIntroCtr.onChangeEpisode(item);
              } catch (_) {}
              break;
            }
          }
        } else if (isLoadPrevious) {
          mediaList.insertAll(0, response.mediaList);
        } else {
          mediaList.addAll(response.mediaList);
        }
      }
    } else {
      res.toast();
    }
  }

  void showMediaListPanel(BuildContext context) {
    final resizable =
        sourceType == SourceType.watchLater && MediaQuery.isPortraitOf(context);
    if (resizable || mediaList.isNotEmpty) {
      Widget panel([ScrollController? scrollController]) => MediaListPanel(
        enableSlide: !resizable,
        mediaList: mediaList,
        scrollController: scrollController,
        initialLoad: resizable ? _initialMediaListLoad : null,
        onChangeEpisode: (episode) {
          try {
            ugcIntroCtr.onChangeEpisode(episode);
          } catch (_) {}
        },
        panelTitle: watchLaterTitle,
        bvid: bvid,
        count: args['count'],
        loadMoreMedia: getMediaList,
        desc: _mediaDesc,
        onReverse: () {
          _mediaDesc = !_mediaDesc;
          getMediaList(isReverse: true);
        },
        loadPrevious: args['isContinuePlaying'] == true
            ? () => getMediaList(isLoadPrevious: true)
            : null,
        onDelete:
            sourceType == SourceType.watchLater ||
                (sourceType == SourceType.fav && args['isOwner'] == true)
            ? (item, index) async {
                if (sourceType == SourceType.watchLater) {
                  final res = await UserHttp.toViewDel(aids: item.aid!);
                  if (res.isSuccess) {
                    mediaList.removeAt(index);
                  }
                } else {
                  final res = await FavHttp.favVideo(
                    resources: '${item.aid}:${item.type}',
                    delIds: '${args['mediaId']}',
                  );
                  if (res.isSuccess) {
                    mediaList.removeAt(index);
                    SmartDialog.showToast('取消收藏');
                  } else {
                    res.toast();
                  }
                }
              }
            : null,
      );
      if (resizable) {
        final videoBounds =
            videoBoundsKey.currentContext?.findRenderObject() as RenderBox?;
        showWatchLaterSheet(
          context,
          videoBottom:
              videoBounds
                  ?.localToGlobal(Offset(0, videoBounds.size.height))
                  .dy ??
              (MediaQuery.viewPaddingOf(context).top + videoHeight),
          allowVideoTouch: Pref.watchLaterVideoTouch,
          darkVideoPage: plPlayerController.darkVideoPage,
          buildPlaylist: panel,
        );
      } else if (plPlayerController.isFullScreen.value || showVideoSheet) {
        PageUtils.showVideoBottomSheet(
          context,
          useSharedSurface: true,
          panelTheme: plPlayerController.darkVideoPage
              ? ThemeUtils.darkTheme
              : null,
          child: panel(),
        );
      } else {
        childKey.currentState?.showBottomSheet(
          constraints: const BoxConstraints(),
          (context) => panel(),
        );
      }
    } else {
      getMediaList();
    }
  }

  bool isPortrait = true;

  bool get horizontalScreen => plPlayerController.horizontalScreen;

  bool get showVideoSheet =>
      (!horizontalScreen && !isPortrait) || plPlayerController.isDesktopPip;

  @override
  late final RxString videoLabel = ''.obs;
  @override
  int? get timeLength => data.timeLength;
  @override
  BlockConfigMixin get blockConfig => plPlayerController;
  @override
  Player? get player => plPlayerController.videoPlayerController;
  @override
  bool get isFullScreen => plPlayerController.isFullScreen.value;
  @override
  bool get autoPlay => _autoPlay.value;
  set autoPlay(bool value) => _autoPlay.value = value;
  @override
  bool get preInitPlayer => plPlayerController.preInitPlayer;
  @override
  int get currPosInMilliseconds =>
      defaultST?.inMilliseconds ?? plPlayerController.positionInMilliseconds;
  @override
  Future<void> seekTo(Duration duration) => plPlayerController.seekTo(duration);

  @override
  Widget buildItem(Object item, Animation<double> animation) {
    final theme = ThemeUtils.theme;
    return Align(
      alignment: Alignment.centerLeft,
      child: SlideTransition(
        position: animation.drive(
          Tween<Offset>(
            begin: const Offset(-1.0, 0.0),
            end: Offset.zero,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: GestureDetector(
            onHorizontalDragUpdate: (DragUpdateDetails details) {
              if (details.delta.dx < 0) {
                onRemoveItem(listData.indexOf(item), item);
              }
            },
            child: SearchText(
              bgColor: theme.colorScheme.secondaryContainer.withValues(
                alpha: 0.8,
              ),
              textColor: theme.colorScheme.onSecondaryContainer,
              padding: const .symmetric(horizontal: 8, vertical: 4),
              fontSize: 14,
              text: item is SegmentModel
                  ? '跳过: ${item.segmentType.shortTitle}'
                  : '上次看到第${(item as int) + 1}P，点击跳转',
              onTap: (_) {
                if (item is int) {
                  try {
                    final part = ugcIntroCtr.videoDetail.value.pages![item];
                    ugcIntroCtr.onChangeEpisode(part);
                    SmartDialog.showToast('已跳至第${item + 1}P');
                  } catch (e) {
                    if (kDebugMode) debugPrint('$e');
                    SmartDialog.showToast('跳转失败');
                  }
                  onRemoveItem(listData.indexOf(item), item);
                } else if (item is SegmentModel) {
                  onSkip(item);
                  onRemoveItem(listData.indexOf(item), item);
                }
              },
            ),
          ),
        ),
      ),
    );
  }

  ({int mode, int fontSize, Color color})? dmConfig;
  String? savedDanmaku;

  /// 发送弹幕
  Future<void> showShootDanmakuSheet() async {
    if (plPlayerController.dmState.contains(cid.value)) {
      SmartDialog.showToast('UP主已关闭弹幕');
      return;
    }
    final isPlaying =
        _autoPlay.value && plPlayerController.playerStatus.isPlaying;
    if (isPlaying) {
      await plPlayerController.pause();
    }
    await Get.key.currentState!.push(
      PublishRoute(
        pageBuilder: (buildContext, animation, secondaryAnimation) {
          final child = SendDanmakuPanel(
            cid: cid.value,
            bvid: bvid,
            progress: plPlayerController.positionInMilliseconds,
            initialValue: savedDanmaku,
            onSave: (danmaku) => savedDanmaku = danmaku,
            onSuccess: (danmakuModel) {
              savedDanmaku = null;
              plPlayerController.danmakuController?.addDanmaku(danmakuModel);
            },
            dmConfig: dmConfig,
            onSaveDmConfig: (dmConfig) => this.dmConfig = dmConfig,
          );
          if (plPlayerController.darkVideoPage) {
            return Theme(data: ThemeUtils.darkTheme, child: child);
          }
          return child;
        },
      ),
    );
    if (isPlaying) {
      plPlayerController.play();
    }
  }

  VideoItem findVideoByQa(int qa, {bool setCodecs = false}) {
    /// 根据currentVideoQa和currentDecodeFormats 重新设置videoUrl
    final videoList = data.dash!.video!.where((i) => i.id == qa).toList();

    final currentCodes = currentDecodeFormats.codes;
    VideoItem? bestVideo;
    int bestIndex = preferCodecs.length;
    for (final video in videoList) {
      final codecs = video.codecs!;
      if (currentCodes.any(codecs.startsWith)) {
        return video;
      }
      for (int i = 0; i < bestIndex; i++) {
        if (preferCodecs[i].codes.any(codecs.startsWith)) {
          bestIndex = i;
          bestVideo = video;
          break;
        }
      }
    }

    if (setCodecs) {
      if (bestIndex < preferCodecs.length) {
        currentDecodeFormats = preferCodecs[bestIndex];
      } else {
        currentDecodeFormats = VideoDecodeFormatType.fromString(
          videoList.first.codecs!,
        );
      }
    }

    return bestVideo ?? videoList.first;
  }

  /// 更新画质、音质
  void updatePlayer() {
    final currentVideoQa = this.currentVideoQa.value;
    if (currentVideoQa == null) return;
    _autoPlay.value = true;
    playedTime = plPlayerController.videoPlayerController?.state.position;
    plPlayerController
      ..isBuffering.value = false
      ..buffered.value = 0;

    firstVideo = findVideoByQa(currentVideoQa.code, setCodecs: true);
    final videos = VideoUtils.playbackUrls(firstVideo.playUrls);
    videoUrl = videos.first;
    var audios = const <String>[];

    /// 根据currentAudioQa 重新设置audioUrl
    if (currentAudioQa != null) {
      final firstAudio = data.dash!.audio!.firstWhere(
        (i) => i.id == currentAudioQa!.code,
        orElse: () => data.dash!.audio!.first,
      );
      audios = VideoUtils.playbackUrls(firstAudio.playUrls, isAudio: true);
    }
    audioUrl = audios.firstOrNull;
    _backupLines = VideoUtils.backupPlaybackLines(videos, audios);

    playerInit(preserveFrame: Platform.isAndroid);
  }

  Future<void>? initPlayerIfNeeded(
    bool autoFullScreenFlag, {
    bool reload = false,
  }) {
    if (_autoPlay.value ||
        (plPlayerController.preInitPlayer && !plPlayerController.processing) &&
            (isFileSource
                ? true
                : videoPlayerKey.currentState?.mounted == true)) {
      return playerInit(
        autoFullScreenFlag: autoFullScreenFlag && _autoPlay.value,
        preserveFrame:
            reload &&
            Platform.isAndroid &&
            videoState.value &&
            plPlayerController.cid == cid.value &&
            PlPlayerController.playOwner?.tag == heroTag,
      );
    }
    return null;
  }

  Future<void> playerInit({
    bool? autoplay,
    Duration? resumeAt,
    bool autoFullScreenFlag = false,
    bool preserveFrame = false,
  }) async {
    final generation = _videoUrlGeneration;
    Duration? seek = resumeAt;
    if (seek == null) {
      seek = defaultST ?? playedTime;
      if (seek == .zero) seek = null;
      seek ??= getFirstSegment();
    }
    await plPlayerController.setDataSource(
      isFileSource
          ? FileSource(
              dir: args['dirPath'],
              typeTag: entry.typeTag!,
              isMp4: entry.mediaType == 1,
              hasDashAudio: entry.hasDashAudio,
            )
          : NetworkSource(
              videoSource: videoUrl!,
              audioSource: audioUrl,
              alternates: _backupLines,
            ),
      seekTo: seek,
      audioMode: onlyPlayAudio,
      duration: data.timeLength == null
          ? null
          : Duration(milliseconds: data.timeLength!),
      isVertical: isVertical.value,
      aid: aid,
      bvid: bvid,
      cid: cid.value,
      autoplay: autoplay ?? _autoPlay.value,
      epid: isUgc ? null : epId,
      seasonId: isUgc ? null : seasonId,
      pgcType: isUgc ? null : pgcType,
      videoType: videoType,
      onInit: () {
        if (isClosed || generation != _videoUrlGeneration) return;
        videoState.value = true;
        unawaited(setSubtitle(vttSubtitlesIndex.value, restore: true));
      },
      width: firstVideo.width,
      height: firstVideo.height,
      volume: volume,
      autoFullScreenFlag: autoFullScreenFlag,
      preserveFrame: preserveFrame,
      freshVideoOutput:
          args['coverTransition'] != null &&
          !videoState.value &&
          !onlyPlayAudio.value,
      rotate: _rotate,
      watchMedia: _statsMedia(),
    );

    if (isClosed || generation != _videoUrlGeneration) return;

    if (plPlayerController.enableBlock) {
      initSkip();
    }

    if (!isFileSource) {
      if (_playInfoGeneration != _subtitleGeneration) {
        _queryPlayInfo();
      }

      if (!onlyPlayAudio.value &&
          plPlayerController.showDmChart &&
          dmTrend.value == null) {
        _getDmTrend();
      }
    }

    defaultST = null;
  }

  WatchMedia Function() _statsMedia() {
    final mediaBvid = bvid;
    final mediaCid = cid.value;
    final sourceEntry = isFileSource ? entry : null;
    final episode = epId ?? sourceEntry?.ep?.episodeId ?? 0;
    final kind = switch (videoType) {
      .pgc => WatchKind.series,
      .pugv => WatchKind.course,
      .ugc => episode == 0 ? WatchKind.video : WatchKind.series,
    };
    final sourceTitle = args['bvid'] == mediaBvid
        ? args['title'] as String?
        : null;
    final sourceCover = cover.value;
    return () {
      final detail = isUgc && sourceEntry == null
          ? ugcIntroCtr.videoDetail.value
          : null;
      final ugc = detail?.bvid == mediaBvid ? detail : null;
      final series = !isUgc && sourceEntry == null ? pgcIntroCtr.pgcItem : null;
      final episodeInfo = series?.findEpisode(episode).$1;
      final title =
          sourceEntry?.showTitle ??
          (series?.title == null || episodeInfo?.showTitle == null
              ? series?.title
              : '${series!.title} · ${episodeInfo!.showTitle}') ??
          ugc?.title ??
          sourceTitle ??
          mediaBvid;
      return WatchMedia(
        id: episode == 0 ? mediaBvid : 'episode:$episode',
        title: title,
        kind: kind,
        bvid: mediaBvid,
        cover: episodeInfo?.cover ?? ugc?.pic ?? sourceCover,
        creator:
            sourceEntry?.ownerName ??
            ugc?.owner?.name ??
            series?.upInfo?.uname ??
            '',
        creatorId:
            sourceEntry?.ownerId ?? ugc?.owner?.mid ?? series?.upInfo?.mid ?? 0,
        zone: switch (kind) {
          .series => '番剧与影视',
          .course => '课程',
          _ => ugc?.tname ?? '',
        },
        cid: mediaCid,
        episode: episode,
        offline: sourceEntry != null,
      );
    };
  }

  Future<void> toggleListening() async {
    if (isClosed || (!isFileSource && videoUrl == null)) return;
    final controller = plPlayerController;
    final player = controller.videoPlayerController;
    if (controller.processing || player == null) return;
    final state = player.state;
    final position = state.position;
    final wasPlaying = state.playing;
    onlyPlayAudio.toggle();
    await playerInit(autoplay: wasPlaying, resumeAt: position);
  }

  bool isQuerying = false;
  int _videoUrlGeneration = 0;

  final languages = Rxn<List<LanguageItem>>();
  final currLang = Rxn<String>();
  void setLanguage(String language) {
    if (currLang.value == language) return;
    if (!isLoginVideo) {
      SmartDialog.showToast('账号未登录');
      return;
    }
    currLang.value = language;
    queryVideoUrl(fromReset: true);
  }

  EpisodePlayRequest _episodeRequest(String bvid, int cid, int? epId) => (
    account: Accounts.video,
    cid: cid,
    bvid: bvid,
    epId: epId,
    seasonId: seasonId,
    tryLook: plPlayerController.tryLook,
    videoType: _actualVideoType ?? videoType,
    voiceBalance: plPlayerController.enableAudioNormalization,
  );

  void prefetchNextEpisode(ugc.BaseEpisodeItem? episode) {
    final nextCid = episode?.cid;
    if (episode == null || nextCid == null || nextCid == cid.value) {
      cancelNextEpisodePrefetch();
      return;
    }
    final request = _episodeRequest(
      episode.bvid ?? bvid,
      nextCid,
      isUgc ? epId : episode.epId ?? episode.id,
    );
    final quality = plPlayerController.cacheVideoQa!;
    final codecs = preferCodecs;
    (_nextEpisodePrefetch ??= NextEpisodePrefetch(
      accountChanges: Accounts.playbackAccountRevision,
      configChanges: MxConfigBus.instance.revision(.player),
      enabled: () => Pref.nextEpisodePrefetch,
    )).start(
      request,
      withDetail: isUgc && request.bvid != bvid,
      warm: (response, cancel) => NextEpisodePrefetch.warmConnection(
        response,
        cancel,
        quality: quality,
        codecs: codecs,
      ),
    );
  }

  void cancelNextEpisodePrefetch() => _nextEpisodePrefetch?.clear();

  Future<VideoDetailData?>? takeNextEpisodeDetail() {
    final detail = _prefetchedEpisodeDetail;
    _prefetchedEpisodeDetail = null;
    return detail;
  }

  Future<void> _supplementVideoQualities(
    PlayUrlModel target,
    int quality,
    int generation,
  ) async {
    final result = await _episodeRequest(
      bvid,
      cid.value,
      epId,
    ).fetch(quality: quality, language: currLang.value);
    if (isClosed || generation != _videoUrlGeneration) return;
    if (result case Success(:final response)) {
      target.dash!.video!.merge(response.dash?.video);
    }
  }

  Volume? volume;

  // 视频链接
  /// TODO: merge [DownloadHttp.getVideoUrl].
  Future<void> queryVideoUrl({
    bool fromReset = false,
    bool autoFullScreenFlag = false,
  }) async {
    if (isFileSource) {
      return initPlayerIfNeeded(autoFullScreenFlag);
    }
    if (isQuerying && !fromReset) {
      return;
    }
    final generation = ++_videoUrlGeneration;
    isQuerying = true;
    try {
      await _queryVideoUrl(fromReset, autoFullScreenFlag, generation);
    } finally {
      if (generation == _videoUrlGeneration) isQuerying = false;
    }
  }

  @pragma('vm:prefer-inline')
  Future<void> _queryVideoUrl(
    bool fromReset,
    bool autoFullScreenFlag,
    int generation,
  ) async {
    final request = _episodeRequest(bvid, cid.value, epId);
    final language = currLang.value;
    final prefetched =
        !fromReset && language == null && Pref.nextEpisodePrefetch
        ? _nextEpisodePrefetch?.take(request)
        : null;
    if (prefetched == null) cancelNextEpisodePrefetch();
    _prefetchedEpisodeDetail = prefetched?.detail;
    final play =
        (!fromReset ? tapPrefetch?.takePlay(bvid, cid.value) : null) ??
        (prefetched?.play.then<LoadingState<PlayUrlModel>>((response) {
              if (response != null) return Success(response);
              if (isClosed || generation != _videoUrlGeneration) {
                return LoadingState<PlayUrlModel>.loading();
              }
              return request.fetch(quality: VideoQuality.hdrVivid.code);
            }) ??
            request.fetch(
              quality: VideoQuality.hdrVivid.code,
              language: language,
            ));
    if (plPlayerController.enableSponsorBlock && isBlock && !fromReset) {
      querySponsorBlock(bvid: bvid, cid: cid.value);
    }
    final (isWiFi, result) = await (
      PlatformUtils.isMobile || Platform.isLinux
          ? ConnectivityUtils.isWiFi
          : Future<bool?>.value(null),
      play,
    ).wait;
    if (isClosed || generation != _videoUrlGeneration) return;
    if (isWiFi != null) {
      if (plPlayerController.cacheVideoQa == null) {
        plPlayerController
          ..cacheVideoQa = isWiFi
              ? Pref.defaultVideoQa
              : Pref.defaultVideoQaCellular
          ..cacheAudioQa = isWiFi
              ? Pref.defaultAudioQa
              : Pref.defaultAudioQaCellular;
      }
      preferCodecs = isWiFi ? Pref.preferCodecs : Pref.preferCodecsCellular;
    }

    if (result case Success(:final response)) {
      final cacheVideoQa = plPlayerController.cacheVideoQa!;
      final qualityForOpen = TapPlaybackPrefetch.qualityForOpen(
        response,
        cacheVideoQa,
      );
      if (qualityForOpen != null) {
        await _supplementVideoQualities(response, qualityForOpen, generation);
        if (isClosed || generation != _videoUrlGeneration) return;
      }
      data = response;

      languages.value = data.language?.items;
      currLang.value = data.curLanguage;

      volume = data.volume;

      if (!fromReset) {
        final progress = args.remove('progress');
        if (progress != null) {
          defaultST = Duration(milliseconds: progress);
        } else {
          defaultST = Duration(milliseconds: data.lastPlayTime);
        }
      }

      if (!isUgc && !fromReset && plPlayerController.enablePgcSkip) {
        if (data.clipInfoList case final clipInfoList?) {
          resetBlock();
          handleSBData(clipInfoList);
        }
      }

      if (data.acceptDesc?.contains('试看') == true) {
        SmartDialog.showToast(
          '该视频为专属视频，仅提供试看',
          displayTime: const Duration(seconds: 3),
        );
      }
      final dash = data.dash;
      if (dash == null) {
        if (data.durl case final durl?) {
          // it will cause all files to be opened simultaneously
          final segments = [
            for (final part in durl) VideoUtils.playbackUrls(part.playUrls),
          ];
          final videos = durl.length == 1
              ? segments.single
              : <String>[
                  for (
                    var line = 0;
                    segments.any((urls) => urls.length > line);
                    line++
                  )
                    'edl://!no_chapters;${[
                      for (final (index, urls) in segments.indexed) (url: line < urls.length ? urls[line] : urls.first, length: durl[index].length! / 1000),
                    ].map((part) => '%${utf8.encode(part.url).length}%${part.url},length=${part.length};').join()}',
                ];
          videoUrl = videos.first;
          _backupLines = VideoUtils.backupPlaybackLines(videos, const []);

          audioUrl = '';

          // 实际为FLV/MP4格式，但已被淘汰，这里仅做兜底处理
          final videoQuality = VideoQuality.fromFormat(
            data.quality!,
            data.supportFormats,
          );
          firstVideo = VideoItem(
            id: data.quality!,
            baseUrl: videoUrl,
            codecs: 'avc1',
            quality: videoQuality,
          );
          _setVideoHeight();
          currentDecodeFormats = VideoDecodeFormatType.AVC;
          currentVideoQa.value = videoQuality;
          await initPlayerIfNeeded(autoFullScreenFlag, reload: fromReset);
          return;
        } else {
          SmartDialog.showToast('视频资源不存在');
          _autoPlay.value = false;
          videoState.value = false;
          if (plPlayerController.isFullScreen.value) {
            plPlayerController.triggerFullScreen(status: false);
          }
          return;
        }
      }

      final video = dash.video;
      if (video == null || video.isEmpty) {
        Utils.reportError(
          'null or empty dash video:\n'
          'bvid: $bvid, cid: $cid, seasonId: $seasonId, epId: $epId, '
          'videoType: $_actualVideoType',
        );
        return;
      }
      final (
        int targetQuality,
        FormatItem targetFormat,
        VideoDecodeFormatType targetDecode,
        VideoItem targetVideo,
      ) = VideoUtils.findTargetVideo(
        video,
        cacheVideoQa,
        response.acceptQuality,
        response.supportFormats!,
        preferCodecs,
      );
      firstVideo = targetVideo;
      currentDecodeFormats = targetDecode;
      currentVideoQa.value = VideoQuality.fromCode(targetQuality);
      _setVideoHeight();
      final videos = VideoUtils.playbackUrls(firstVideo.playUrls);
      videoUrl = videos.first;

      var audios = const <String>[];
      final audioList = dash.audio;
      if (audioList != null && audioList.isNotEmpty) {
        final firstAudio = VideoUtils.findTargetAudio(
          audioList,
          plPlayerController.cacheAudioQa,
        );
        audios = VideoUtils.playbackUrls(firstAudio.playUrls, isAudio: true);
        currentAudioQa = AudioQuality.fromCode(firstAudio.id);
      } else {
        currentAudioQa = null;
      }
      audioUrl = audios.firstOrNull;
      _backupLines = VideoUtils.backupPlaybackLines(videos, audios);
      await initPlayerIfNeeded(autoFullScreenFlag, reload: fromReset);
      if (!isClosed &&
          generation == _videoUrlGeneration &&
          qualityForOpen == null) {
        final quality = response.missingVideoQualityBelowHighest;
        if (quality != -1) {
          unawaited(_supplementVideoQualities(response, quality, generation));
        }
      }
    } else {
      _autoPlay.value = false;
      videoState.value = false;
      if (plPlayerController.isFullScreen.value) {
        plPlayerController.triggerFullScreen(status: false);
      }
      result.toast();
    }
  }

  late final List<PostSegmentModel> postList = <PostSegmentModel>[];
  void onBlock(BuildContext context) {
    if (postList.isEmpty) {
      postList.add(
        PostSegmentModel(
          segment: Pair(
            first: 0,
            second: plPlayerController.positionInMilliseconds / 1000,
          ),
          category: SegmentType.sponsor,
          actionType: ActionType.skip,
        ),
      );
    }
    if (plPlayerController.isFullScreen.value || showVideoSheet) {
      final child = PostPanel(
        enableSlide: false,
        videoDetailController: this,
        plPlayerController: plPlayerController,
      );
      PageUtils.showVideoBottomSheet(
        context,
        useSharedSurface: true,
        panelTheme: plPlayerController.darkVideoPage
            ? ThemeUtils.darkTheme
            : null,
        child: child,
      );
    } else {
      childKey.currentState?.showBottomSheet(
        constraints: const BoxConstraints(),
        (context) => PostPanel(
          videoDetailController: this,
          plPlayerController: plPlayerController,
        ),
      );
    }
  }

  late final showVP = true.obs;
  late final viewPointList = <ViewPointSegment>[].obs;

  final RxList<Subtitle> subtitles = RxList<Subtitle>();
  final Map<int, SubtitleData> vttSubtitles = {};
  late final vttSubtitlesIndex = (-1).obs;
  final secondarySubtitleChoice = 0.obs;
  final secondarySubtitle = Rxn<SubtitleTimeline>();
  int _subtitleGeneration = 0;
  int? _playInfoGeneration;
  int _primaryRequest = 0;
  int _secondaryRequest = 0;

  Future<SubtitleData?> loadFileSubtitle({
    required String path,
    required String fileName,
    int? cacheIndex,
  }) async {
    final generation = _subtitleGeneration;
    final SubtitleData data;
    if (SubtitleUtils.isJson(fileName)) {
      final file = File(path);
      final stream = file.openRead().transform(utf8.decoder);
      final buffer = StringBuffer();
      await for (final chunk in stream) {
        if (isClosed) return null;
        buffer.write(chunk);
      }
      if (isClosed) return null;
      String sub = buffer.toString();
      sub = await compute<List, String>(
        SubtitleUtils.json2Vtt,
        jsonDecode(sub)['body'],
      );
      if (isClosed || generation != _subtitleGeneration) return null;
      data = (isData: true, id: sub);
    } else {
      data = (isData: false, id: path);
    }
    if (cacheIndex != null) vttSubtitles[cacheIndex] = data;
    return data;
  }

  Future<SubtitleData?> _subtitleData(int index) async {
    if (vttSubtitles[index] case final data?) return data;
    final raw = subtitles[index];
    if (raw is LocalSubtitle) {
      return loadFileSubtitle(
        path: raw.path,
        fileName: PathUtils.subtitleExt,
        cacheIndex: index,
      );
    }
    final generation = _subtitleGeneration;
    final result = await VideoHttp.getSubtitles(raw.subtitleUrl!);
    if (isClosed || generation != _subtitleGeneration || result == null) {
      return null;
    }
    return vttSubtitles[index] = (isData: true, id: result);
  }

  Future<void> setSubtitle(
    int index, {
    int? secondaryChoice,
    bool restore = false,
  }) async {
    if (index < 0 || isClosed) return;
    final generation = _subtitleGeneration;
    final request = restore ? _primaryRequest : ++_primaryRequest;
    if (index == 0) {
      if (!restore) {
        ++_secondaryRequest;
        secondarySubtitle.value = null;
      }
      await plPlayerController.videoPlayerController?.setSubtitleTrack(.no());
      if (!isClosed &&
          generation == _subtitleGeneration &&
          request == _primaryRequest) {
        vttSubtitlesIndex.value = index;
      }
      return;
    }

    final subtitle = await _subtitleData(index - 1);
    if (subtitle == null ||
        isClosed ||
        generation != _subtitleGeneration ||
        request != _primaryRequest) {
      return;
    }
    final sub = subtitles[index - 1];
    final subUri = subtitle.isData ? 'memory://${subtitle.id}' : subtitle.id;
    await plPlayerController.videoPlayerController?.setSubtitleTrack(
      SubtitleTrack(subUri, sub.lanDoc, sub.lan, uri: true),
    );
    if (isClosed ||
        generation != _subtitleGeneration ||
        request != _primaryRequest) {
      return;
    }
    if (restore) return;
    vttSubtitlesIndex.value = index;
    await setSecondarySubtitle(
      secondaryChoice ?? secondarySubtitleChoice.value,
    );
  }

  bool supportsSecondarySubtitle(int index) {
    final data = vttSubtitles[index];
    if (data == null || data.isData) return true;
    final path = data.id.toLowerCase();
    return path.endsWith('.vtt') || path.endsWith('.srt');
  }

  Future<void> setSecondarySubtitle(int choice) async {
    final generation = _subtitleGeneration;
    final request = ++_secondaryRequest;
    secondarySubtitleChoice.value = choice;
    secondarySubtitle.value = null;
    final index = DualSubtitle.secondaryIndex(
      vttSubtitlesIndex.value,
      choice,
      [for (final sub in subtitles) sub.lan],
    );
    if (index == 0 || !supportsSecondarySubtitle(index - 1)) return;
    final data = await _subtitleData(index - 1);
    if (isClosed ||
        generation != _subtitleGeneration ||
        request != _secondaryRequest) {
      return;
    }
    if (data == null) {
      SmartDialog.showToast('无法加载副字幕');
      return;
    }
    try {
      final source = data.isData ? data.id : await File(data.id).readAsString();
      final timeline = await compute(SubtitleTimeline.parse, source);
      if (isClosed ||
          generation != _subtitleGeneration ||
          request != _secondaryRequest) {
        return;
      }
      if (timeline.isEmpty) {
        SmartDialog.showToast('副字幕没有可显示的内容');
      } else {
        secondarySubtitle.value = timeline;
      }
    } on FileSystemException catch (error, stack) {
      Utils.reportError(error, stack);
      if (!isClosed &&
          generation == _subtitleGeneration &&
          request == _secondaryRequest) {
        SmartDialog.showToast('无法读取副字幕文件');
      }
    }
  }

  // interactive video
  int? graphVersion;
  EdgeInfoData? steinEdgeInfo;
  late final RxBool showSteinEdgeInfo = false.obs;

  Future<void> getSteinEdgeInfo([int? edgeId]) async {
    steinEdgeInfo = null;
    try {
      final res = await Request().get(
        '/x/stein/edgeinfo_v2',
        queryParameters: {
          'bvid': bvid,
          'graph_version': graphVersion,
          'edge_id': ?edgeId,
        },
      );
      if (res.data['code'] == 0) {
        steinEdgeInfo = EdgeInfoData.fromJson(res.data['data']);
      } else {
        if (kDebugMode) {
          debugPrint('getSteinEdgeInfo error: ${res.data['message']}');
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('getSteinEdgeInfo: $e');
    }
  }

  late bool continuePlayingPart = Pref.continuePlayingPart;

  Future<void> _queryPlayInfo() async {
    final subtitleGeneration = _subtitleGeneration;
    _playInfoGeneration = subtitleGeneration;
    if (plPlayerController.showViewPoints) {
      viewPointList.clear();
    }
    final res = await VideoHttp.playInfo(
      bvid: bvid,
      cid: cid.value,
      seasonId: seasonId,
      epId: epId,
    );
    if (isClosed || subtitleGeneration != _subtitleGeneration) return;
    if (res case Success(:final response)) {
      // interactive video
      if (isUgc && graphVersion == null) {
        try {
          if (ugcIntroCtr.videoDetail.value.rights?.isSteinGate == 1) {
            graphVersion = response.interaction?.graphVersion;
            getSteinEdgeInfo();
          }
        } catch (e) {
          if (kDebugMode) debugPrint('handle stein: $e');
        }
      }

      if (isUgc && continuePlayingPart) {
        continuePlayingPart = false;
        final lastCid = response.lastPlayCid;
        if (lastCid != null && lastCid != 0 && lastCid != cid.value) {
          try {
            final pages = ugcIntroCtr.videoDetail.value.pages;
            if (pages != null && pages.length > 1) {
              final index = pages.indexWhere((item) => item.cid == lastCid);
              if (index != -1) {
                onAddItem(index);
              }
            }
          } catch (_) {}
        }
      }

      if (plPlayerController.showViewPoints &&
          response.viewPoints?.firstOrNull?.type == 2) {
        try {
          final duration = (data.timeLength! / 1000);
          viewPointList.value = response.viewPoints!
              .map((e) => e.toSegment(duration))
              .toList();
        } catch (_) {}
      }

      if (response.subtitle?.subtitles case final sub? when (sub.isNotEmpty)) {
        _setSubtitle(sub);
      } else if (!Accounts.main.isLogin) {
        final res = await DmGrpc.dmView(aid, cid.value);
        if (isClosed || subtitleGeneration != _subtitleGeneration) return;
        if (res case Success(:final response)) {
          if (DmGrpc.dmViewToSubtitle(response) case final sub?
              when (sub.isNotEmpty)) {
            _setSubtitle(sub);
          }
        } else {
          res.toast();
        }
      }
    }
  }

  Future<void> _setSubtitle(List<Subtitle> sub) async {
    final generation = _subtitleGeneration;
    final request = _primaryRequest;
    if (subtitles.isNotEmpty) {
      subtitles.addAll(sub);
      if (vttSubtitlesIndex.value > 0 && secondarySubtitle.value == null) {
        await setSecondarySubtitle(secondarySubtitleChoice.value);
      }
      return;
    }
    subtitles.value = sub;
    final idx = switch (Pref.subtitlePreferenceV2) {
      .off => 0,
      .on => 1,
      .withoutAi => sub.first.lan.startsWith('ai') ? 0 : 1,
      .auto =>
        !sub.first.lan.startsWith('ai') ||
                (PlatformUtils.isMobile &&
                    (await FlutterVolumeController.getVolume() ?? 0.0) <= 0.0)
            ? 1
            : 0,
    };
    if (!isClosed &&
        generation == _subtitleGeneration &&
        request == _primaryRequest) {
      await setSubtitle(idx);
    }
  }

  void updateMediaListHistory(int aid) {
    if (args['sortField'] != null) {
      VideoHttp.medialistHistory(
        desc: _mediaDesc ? 1 : 0,
        oid: aid,
        upperMid: args['mediaId'],
      );
    }
  }

  void makeHeartBeat() {
    if (plPlayerController.enableHeart &&
        !plPlayerController.playerStatus.isCompleted &&
        playedTime != null) {
      try {
        plPlayerController.makeHeartBeat(
          data.timeLength != null
              ? (data.timeLength! - playedTime!.inMilliseconds).abs() <= 1000
                    ? -1
                    : playedTime!.inSeconds
              : playedTime!.inSeconds,
          type: HeartBeatType.completed,
          isManual: true,
          aid: aid,
          bvid: bvid,
          cid: cid.value,
          epid: isUgc ? null : epId,
          seasonId: isUgc ? null : seasonId,
          pgcType: isUgc ? null : pgcType,
          videoType: videoType,
        );
      } catch (_) {}
    }
  }

  @override
  void onClose() {
    _nextEpisodePrefetch?.dispose();
    cid.close();
    videoTransformController.dispose();
    if (isFileSource) {
      cacheLocalProgress();
    }
    introScrollCtr?.dispose();
    introScrollCtr = null;
    tabCtr.dispose();
    _scrollCtr?.dispose();
    animController
      ?..removeListener(_animListener)
      ..dispose();
    subtitles.clear();
    vttSubtitles.clear();
    super.onClose();
  }

  void onReset({bool isStein = false}) {
    ++_videoUrlGeneration;
    isQuerying = false;
    tapPrefetch = null;
    _prefetchedEpisodeDetail = null;
    if (isFileSource) {
      cacheLocalProgress();
    }

    playedTime = null;
    defaultST = null;
    videoUrl = null;
    audioUrl = null;
    _backupLines = const [];

    // danmaku
    savedDanmaku = null;

    // subtitle
    ++_subtitleGeneration;
    if (secondarySubtitleChoice.value > 0) secondarySubtitleChoice.value = 0;
    secondarySubtitle.value = null;
    subtitles.clear();
    vttSubtitlesIndex.value = -1;
    vttSubtitles.clear();

    // sponsor block
    if (blockConfig.enableBlock) {
      resetBlock();
    }

    // view point
    if (plPlayerController.showViewPoints) {
      viewPointList.clear();
    }

    // volume
    volume = null;

    if (!isFileSource) {
      // language
      languages.value = null;
      currLang.value = null;

      // dm trend
      if (plPlayerController.showDmChart) {
        dmTrend.value = null;
      }

      // interactive video
      if (!isStein) {
        graphVersion = null;
      }
      steinEdgeInfo = null;
      showSteinEdgeInfo.value = false;
    }
  }

  late final Rx<LoadingState<List<double>>?> dmTrend =
      Rx<LoadingState<List<double>>?>(null);
  late final RxBool showDmTrendChart = true.obs;

  Future<void> _getDmTrend() async {
    dmTrend.value = LoadingState<List<double>>.loading();
    try {
      final res = await Request().get(
        'https://bvc.bilivideo.com/pbp/data',
        queryParameters: {
          'aid': aid,
          'bvid': bvid,
          'cid': cid.value,
          'r': 'loader',
        },
        options: Options(
          headers: {
            'user-agent': BrowserUa.pc,
            'origin': 'https://www.bilibili.com',
            'referer': 'https://www.bilibili.com/video/$bvid',
          },
        ),
      );
      dynamic json;
      try {
        json = (res.data['modules'] as List).first['params']['data'];
      } catch (_) {
        json = res.data;
      }
      final data = PbpData.fromJson(json);
      final stepSec = data.stepSec ?? 0;
      if (stepSec != 0 && data.events?.eDefault?.isNotEmpty == true) {
        dmTrend.value = Success(data.events!.eDefault!);
        return;
      }
      dmTrend.value = const Error(null);
    } catch (e) {
      dmTrend.value = const Error(null);
      if (kDebugMode) debugPrint('_getDmTrend: $e');
    }
  }

  void showNoteList(BuildContext context) {
    String? title;
    try {
      title = ugcIntroCtr.videoDetail.value.title;
    } catch (_) {}
    if (plPlayerController.isFullScreen.value || showVideoSheet) {
      final child = NoteListPage(
        oid: aid,
        enableSlide: false,
        heroTag: heroTag,
        isStein: graphVersion != null,
        title: title,
      );
      PageUtils.showVideoBottomSheet(
        context,
        useSharedSurface: true,
        panelTheme: plPlayerController.darkVideoPage
            ? ThemeUtils.darkTheme
            : null,
        child: child,
      );
    } else {
      childKey.currentState?.showBottomSheet(
        constraints: const BoxConstraints(),
        (context) => NoteListPage(
          oid: aid,
          heroTag: heroTag,
          isStein: graphVersion != null,
          title: title,
        ),
      );
    }
  }

  @pragma('vm:notify-debugger-on-exception')
  bool onSkipSegment() {
    try {
      if (plPlayerController.enableBlock) {
        if (listData.lastOrNull case final SegmentModel item) {
          onSkip(item);
          onRemoveItem(listData.indexOf(item), item);
          return true;
        }
      }
    } catch (e, s) {
      Utils.reportError(e, s);
    }
    return false;
  }

  void toAudioPage() {
    int? id;
    int? extraId;
    PlaylistSource from = PlaylistSource.UP_ARCHIVE;
    if (isPlayAll) {
      id = args['mediaId'];
      extraId = sourceType.extraId;
      from = sourceType.playlistSource!;
    } else if (isUgc) {
      try {
        id = ugcIntroCtr.videoDetail.value.ugcSeason?.id;
        if (id != null) {
          extraId = 8;
          from = PlaylistSource.MEDIA_LIST;
        }
      } catch (_) {}
    }
    AudioPage.toAudioPage(
      itemType: 1,
      id: id,
      oid: aid,
      subId: [cid.value],
      from: from,
      heroTag: _autoPlay.value ? heroTag : null,
      start: playedTime,
      audioUrl: audioUrl,
      extraId: extraId,
    );
  }

  Future<void> onDownload(BuildContext context) async {
    VideoDetailData? videoDetail;
    List<ugc.BaseEpisodeItem>? episodes;
    PgcInfoModel? pgcItem;
    if (isUgc) {
      try {
        videoDetail = ugcIntroCtr.videoDetail.value;
        if (videoDetail.ugcSeason?.sections case final sections?) {
          episodes = <ugc.BaseEpisodeItem>[];
          for (final i in sections) {
            if (i.episodes case final e?) {
              episodes.addAll(e);
            }
          }
        } else {
          episodes = videoDetail.pages;
        }
      } catch (e, s) {
        if (kDebugMode) {
          debugPrint('download ugc: $e\n\n$s');
        }
      }
    } else {
      try {
        pgcItem = pgcIntroCtr.pgcItem;
        episodes = pgcItem.episodes;
      } catch (e, s) {
        if (kDebugMode) {
          debugPrint('download pgc: $e\n\n$s');
        }
      }
    }
    if (episodes != null && episodes.isNotEmpty) {
      final downloadService = Get.find<DownloadService>();
      await downloadService.waitForInitialization;
      if (!context.mounted) {
        return;
      }
      final Set<int> cidSet = downloadService.downloadList
          .followedBy(downloadService.waitDownloadQueue)
          .map((e) => e.cid)
          .toSet();
      final targetCid = isUgc ? ugcIntroCtr.seasonCid ?? cid.value : cid.value;
      final index = episodes.indexWhere((e) => e.cid == targetCid);

      showModalBottomSheet(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        constraints: BoxConstraints(
          maxWidth: min(640, MediaQuery.shortestSideOf(context)),
        ),
        builder: (context) {
          final maxChildSize =
              PlatformUtils.isMobile && !MediaQuery.isPortraitOf(context)
              ? 1.0
              : 0.7;
          return DraggableScrollableSheet(
            snap: true,
            expand: false,
            minChildSize: 0,
            snapSizes: [maxChildSize],
            maxChildSize: maxChildSize,
            initialChildSize: maxChildSize,
            builder: (context, scrollController) => DownloadPanel(
              index: index,
              videoDetail: videoDetail,
              pgcItem: pgcItem,
              episodes: episodes!,
              scrollController: scrollController,
              videoDetailController: this,
              heroTag: heroTag,
              ugcIntroController: isUgc ? ugcIntroCtr : null,
              cidSet: cidSet,
            ),
          );
        },
      );
    }
  }

  void editPlayUrl() {
    String videoUrl = this.videoUrl ?? '';
    String audioUrl = this.audioUrl ?? '';
    Widget textField({
      required String label,
      required String initialValue,
      required ValueChanged<String> onChanged,
    }) => TextFormField(
      minLines: 1,
      maxLines: 3,
      onChanged: onChanged,
      initialValue: initialValue,
      decoration: InputDecoration(
        label: Text(label),
        border: const OutlineInputBorder(),
      ),
    );
    showDialog(
      context: Get.context!,
      builder: (context) => AlertDialog(
        constraints: Style.dialogFixedConstraints,
        title: const Text('播放地址'),
        content: Column(
          spacing: 20,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            textField(
              label: 'Video Url',
              initialValue: videoUrl,
              onChanged: (value) => videoUrl = value,
            ),
            textField(
              label: 'Audio Url',
              initialValue: audioUrl,
              onChanged: (value) => audioUrl = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Get.back();
              this.videoUrl = videoUrl;
              this.audioUrl = audioUrl;
              _backupLines = const [];
              playerInit();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  @pragma('vm:notify-debugger-on-exception')
  Future<void> onCast() async {
    if (isClosed || isFileSource || videoUrl == null) return;
    if (isUgc
        ? !Get.isRegistered<UgcIntroController>(tag: heroTag)
        : !Get.isRegistered<PgcIntroController>(tag: heroTag)) {
      SmartDialog.showToast('投屏信息尚未加载');
      return;
    }
    final currentCid = cid.value;
    final currentQuality = currentVideoQa.value?.code;
    final currentEp = epId;
    final currentAid = aid;
    final episodes = <int, ({String label, int? epId})>{};
    final String castTitle;
    if (isUgc) {
      final detail = Get.find<UgcIntroController>(tag: heroTag)
          .videoDetail
          .value;
      castTitle = detail.title ?? '投屏视频';
      for (final part in detail.pages ?? const []) {
        if (part.cid case final id?) {
          episodes[id] = (label: part.part ?? '第 ${part.page} 集', epId: null);
        }
      }
    } else {
      final intro = Get.find<PgcIntroController>(tag: heroTag);
      castTitle = intro.videoDetail.value.title ?? '投屏视频';
      for (final episode in intro.episodes) {
        if (episode.cid case final id?
            when (episode.epId ?? episode.id) != null) {
          episodes[id] = (
            label:
                episode.showTitle ??
                episode.title ??
                '第 ${episodes.length + 1} 集',
            epId: episode.epId ?? episode.id,
          );
        }
      }
    }
    final qualities = [
      for (final code in (data.acceptQuality ?? const <int>[]).toSet())
        (
          id: code,
          label: VideoQuality.fromFormat(code, data.supportFormats).desc,
        ),
    ];

    Future<DlnaMedia?> resolve(int? id, int? quality) async {
      final target = id ?? currentCid;
      final episode = target == currentCid ? currentEp : episodes[target]?.epId;
      final res = await VideoHttp.tvPlayUrl(
        cid: target,
        objectId: episode ?? currentAid,
        playurlType: episode != null ? 2 : 1,
        qn: quality,
      );
      if (res case Success(:final response)) {
        final urls = response.durl?.firstOrNull?.playUrls;
        if (urls != null && urls.isNotEmpty) {
          return (
            url: VideoUtils.getCdnUrl(urls),
            title: target == currentCid ? castTitle : episodes[target]!.label,
          );
        }
      } else {
        res.toast();
      }
      return null;
    }

    SmartDialog.showLoading();
    final DlnaMedia? media;
    try {
      media = await resolve(currentCid, currentQuality);
    } finally {
      SmartDialog.dismiss();
    }
    if (isClosed) return;
    if (media == null) {
      SmartDialog.showToast('暂无可投屏地址');
      return;
    }
    Get.toNamed(
      '/dlna',
      arguments: DlnaCastRequest(
        media: media,
        episode: currentCid,
        quality: currentQuality,
        episodes: [
          for (final entry in episodes.entries)
            (id: entry.key, label: entry.value.label),
        ],
        qualities: qualities,
        resolve: resolve,
      ),
    );
  }
}
