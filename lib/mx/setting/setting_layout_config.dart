import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/utils/storage_key.dart';

String settingKey(SettingType type, SettingsModel model) => switch (model) {
  SwitchModel(:final setKey) => setKey,
  SplitModel(:final switchModel) => switchModel.setKey,
  NormalModel() ||
  WidgetSettingModel() ||
  PopupModel() => '${type.name}:${model.title ?? model.effectiveTitle}',
};

class MxSettingGroupSpec {
  const MxSettingGroupSpec(this.title, this.keys, {this.isAdvanced = false});

  final String title;
  final List<String> keys;
  final bool isAdvanced;
}

typedef MxSettingGroup = ({
  MxSettingGroupSpec spec,
  List<SettingsModel> items,
});

// List order determines group and item order. The model lists still determine
// what is available on the current platform.
const settingLayout = <SettingType, List<MxSettingGroupSpec>>{
  .playSetting: [
    MxSettingGroupSpec('核心播放', [
      SettingBoxKey.autoSoftwareDecode,
      SettingBoxKey.autoPlaybackLine,
      SettingBoxKey.autoPlayEnable,
      'playSetting:倍速设置',
      'playSetting:播放顺序',
      SettingBoxKey.nextEpisodePrefetch,
      SettingBoxKey.watchLaterVideoTouch,
      SettingBoxKey.continuePlayInBackground,
      SettingBoxKey.autoPiP,
      SettingBoxKey.pipNoDanmaku,
      'playSetting:播放器音量',
      'playSetting:最高音量',
      'playSetting:底部进度条展示',
    ]),
    MxSettingGroupSpec('全屏画面', [
      'playSetting:默认全屏方向',
      'playSetting:全屏控件',
      SettingBoxKey.enableAutoEnter,
      SettingBoxKey.enableAutoExit,
      SettingBoxKey.enableVerticalExpand,
      SettingBoxKey.showFsLockBtn,
      SettingBoxKey.showFsScreenshotBtn,
      SettingBoxKey.showBatteryLevel,
      SettingBoxKey.showFSActionItem,
      SettingBoxKey.enableLongShowControl,
    ]),
    MxSettingGroupSpec('手势交互', [
      SettingBoxKey.enableQuickDouble,
      'playSetting:双击快进/快退时长',
      SettingBoxKey.enableSlideVolumeBrightness,
      SettingBoxKey.setSystemBrightness,
      SettingBoxKey.enableScrollVolume,
      SettingBoxKey.useRelativeSlide,
      'playSetting:滑动快进/快退时长',
      SettingBoxKey.showSeekPreview,
      SettingBoxKey.enableSlideFS,
      SettingBoxKey.fullScreenGestureReverse,
      SettingBoxKey.enableShrinkVideoSize,
      SettingBoxKey.keyboardControl,
    ]),
    MxSettingGroupSpec('详情分P', [
      SettingBoxKey.showRelatedVideo,
      SettingBoxKey.hideBvid,
      SettingBoxKey.hideAvid,
      SettingBoxKey.alwaysExpandIntroPanel,
      SettingBoxKey.expandIntroPanelH,
      SettingBoxKey.horizontalSeasonPanel,
      SettingBoxKey.horizontalMemberPage,
      SettingBoxKey.horizontalPreview,
      SettingBoxKey.showArgueMsg,
      SettingBoxKey.showViewPoints,
      SettingBoxKey.continuePlayingPart,
      SettingBoxKey.reverseFromFirst,
      SettingBoxKey.enableOnlineTotal,
      SettingBoxKey.showDmChart,
    ]),
    MxSettingGroupSpec('字幕直播', [
      'playSetting:自动启用字幕',
      'playSetting:双语字幕',
      'playSetting:字幕时间微调',
      SettingBoxKey.enableDragSubtitle,
      SettingBoxKey.autoWearMedal,
      'playSetting:SuperChat (醒目留言) 显示类型',
      'playSetting:全屏 SuperChat 设置',
    ]),
    MxSettingGroupSpec('进阶与实验', [
      SettingBoxKey.preInitPlayer,
      'playSetting:超分辨率',
      'playSetting:倾斜角度阈值',
      'playSetting:音量均衡',
      SettingBoxKey.enableBackgroundPlay,
      SettingBoxKey.pauseOnMinimize,
      SettingBoxKey.tempPlayerConf,
    ], isAdvanced: true),
  ],
  .styleSetting: [
    MxSettingGroupSpec('主题与配色', [
      'styleSetting:主题模式',
      SettingBoxKey.isPureBlackTheme,
      'styleSetting:应用主题',
      'styleSetting:自定义背景',
      'styleSetting:App字体设置',
      'styleSetting:界面缩放',
      SettingBoxKey.darkVideoPage,
    ]),
    MxSettingGroupSpec('导航与启动', [
      'styleSetting:默认启动页',
      'styleSetting:首页标签页',
      'styleSetting:导航栏顺序',
      SettingBoxKey.horizontalScreen,
      SettingBoxKey.useSideBar,
      SettingBoxKey.hideSideBarLabel,
      SettingBoxKey.optTabletNav,
      SettingBoxKey.enableMYBar,
      SettingBoxKey.enableMall,
      SettingBoxKey.floatingNavBar,
      'styleSetting:底栏显示内容',
      'styleSetting:悬浮底栏高度',
      'styleSetting:悬浮底栏宽度',
      SettingBoxKey.hideTopBar,
      SettingBoxKey.hideBottomBar,
      'styleSetting:顶/底栏收起类型',
      SettingBoxKey.mainTabBarView,
      SettingBoxKey.showRefreshFAB,
      'styleSetting:页面过渡动画',
      SettingBoxKey.directExitOnBack,
    ]),
    MxSettingGroupSpec('列表与图片', [
      'styleSetting:列表宽度（dp）限制',
      'styleSetting:图片质量',
      'styleSetting:查看大图质量',
      'styleSetting:深色下图片颜色叠加',
      'styleSetting:我的页卡片',
      'styleSetting:用户页默认展示TAB',
      SettingBoxKey.showMemberShop,
      SettingBoxKey.showMedal,
      SettingBoxKey.showDecorate,
    ]),
    MxSettingGroupSpec('动态与消息', [
      SettingBoxKey.dynamicsWaterfallFlow,
      'styleSetting:动态页UP主显示位置',
      SettingBoxKey.dynamicsShowAllFollowedUp,
      SettingBoxKey.expandDynLivePanel,
      'styleSetting:动态未读标记',
      'styleSetting:消息未读标记',
      'styleSetting:消息未读类型',
    ]),
    MxSettingGroupSpec('桌面与窗口', [
      SettingBoxKey.showWindowTitleBar,
      SettingBoxKey.showTrayIcon,
      'styleSetting:使用SSD（Server-Side Decoration）',
    ]),
    MxSettingGroupSpec('微调进阶', [
      'styleSetting:屏幕帧率',
      SettingBoxKey.removeSafeArea,
      SettingBoxKey.enableEmoteTooltip,
      'styleSetting:气泡提示不透明度',
      'styleSetting:滑动动画弹簧参数',
    ], isAdvanced: true),
  ],
  .videoSetting: [
    MxSettingGroupSpec('画质与音质', [
      SettingBoxKey.adaptiveVideoRefresh,
      'videoSetting:HDR 输出',
      'videoSetting:HDR 测试',
      'videoSetting:默认画质',
      'videoSetting:默认音质',
      'videoSetting:蜂窝网络画质',
      'videoSetting:蜂窝网络音质',
      'videoSetting:直播默认画质',
      'videoSetting:蜂窝网络直播默认画质',
      SettingBoxKey.p1080,
      'videoSetting:音频输出设备',
    ]),
    MxSettingGroupSpec('解码与硬解', [
      SettingBoxKey.enableHA,
      'videoSetting:首选解码格式',
      'videoSetting:蜂窝网络首选解码格式',
      'videoSetting:硬解模式',
    ]),
    MxSettingGroupSpec('CDN 与网络', [
      'videoSetting:CDN 设置',
      'videoSetting:直播 CDN 设置',
      SettingBoxKey.cdnSpeedTest,
      SettingBoxKey.disableAudioCDN,
      'videoSetting:B站定向流量支持',
    ]),
    MxSettingGroupSpec('mpv 缓冲与同步', [
      'videoSetting:缓冲大小',
      'videoSetting:缓冲时长',
      'videoSetting:直播缓冲大小',
      'videoSetting:直播缓冲时长',
      SettingBoxKey.autoLiveCatchUp,
      'videoSetting:自动同步',
      'videoSetting:视频同步',
    ], isAdvanced: true),
  ],
  .extraSetting: [
    MxSettingGroupSpec('增强与效率', [
      SettingBoxKey.enableSponsorBlock,
      'extraSetting:番剧片头/片尾跳过类型',
      SettingBoxKey.enableQuickFav,
      SettingBoxKey.enableAi,
    ]),
    MxSettingGroupSpec('搜索与浏览', [
      SettingBoxKey.searchSuggestion,
      SettingBoxKey.anonymousSearch,
      'extraSetting:打开受支持的链接',
      SettingBoxKey.recordSearchHistory,
      SettingBoxKey.enableHotKey,
      SettingBoxKey.enableSearchRcmd,
      SettingBoxKey.enableSearchWord,
      SettingBoxKey.showHotRcmd,
      SettingBoxKey.showPgcTimeline,
      SettingBoxKey.openInBrowser,
      SettingBoxKey.enableLivePhoto,
    ]),
    MxSettingGroupSpec('交互与反馈', [
      SettingBoxKey.feedBackEnable,
      SettingBoxKey.disableLikeMsg,
      SettingBoxKey.slideDismissReplyPage,
      SettingBoxKey.enableImgMenu,
      SettingBoxKey.silentDownImg,
      SettingBoxKey.minimizeOnExit,
    ]),
    MxSettingGroupSpec('存储与更新', [
      'extraSetting:最大缓存大小',
      'extraSetting:下载策略',
      'extraSetting:缓存路径',
      SettingBoxKey.enableDocProvider,
      SettingBoxKey.autoUpdate,
    ]),
    MxSettingGroupSpec('网络与底层参数', [
      SettingBoxKey.enableSystemProxy,
      SettingBoxKey.enableHttp2,
      'extraSetting:连接重试次数',
      'extraSetting:连接重试间隔',
      SettingBoxKey.badCertificateCallback,
      'extraSetting:横向滑动阈值',
      'extraSetting:刷新指示器高度',
    ], isAdvanced: true),
  ],
  .recommendSetting: [
    MxSettingGroupSpec('来源与刷新', [
      'recommendSetting:首页推荐来源',
      'recommendSetting:首页视频菜单',
      'recommendSetting:下拉刷新视频数量',
      SettingBoxKey.enableSaveLastData,
      SettingBoxKey.savedRcmdTip,
    ]),
    MxSettingGroupSpec('数值筛选', [
      'recommendSetting:最低播放量',
      'recommendSetting:最短视频时长',
      'recommendSetting:最低点赞率',
      'recommendSetting:最低点赞数',
      'recommendSetting:最近发布',
    ]),
    MxSettingGroupSpec('排除规则', [
      'recommendSetting:标题关键词',
      'recommendSetting:分区关键词',
      'recommendSetting:UP 主昵称或 UID',
      'recommendSetting:导入与导出规则',
    ]),
    MxSettingGroupSpec('筛选范围', [
      'recommendSetting:保留已关注用户的推荐',
      'recommendSetting:过滤竖屏视频',
      'recommendSetting:筛选详情页相关视频',
    ]),
    MxSettingGroupSpec('入口与提示', [
      'recommendSetting:在首页显示筛选入口',
      'recommendSetting:提示筛选条件过严',
    ]),
  ],
  .replySetting: [
    MxSettingGroupSpec('显示与排序', [
      SettingBoxKey.showVideoReply,
      SettingBoxKey.showBangumiReply,
      SettingBoxKey.defaultShowComment,
      'replySetting:评论展示',
      'replySetting:楼中楼评论展示',
      'replySetting:评论折叠行数',
      'replySetting:线程式评论折叠阈值',
      SettingBoxKey.enableWordRe,
    ]),
    MxSettingGroupSpec('过滤与记录', [
      SettingBoxKey.saveReply,
      SettingBoxKey.enableCommAntifraud,
      SettingBoxKey.biliSendCommAntifraud,
      SettingBoxKey.antiGoodsReply,
      'replySetting:屏蔽评论@数量',
      SettingBoxKey.blockAtOnlyReply,
      SettingBoxKey.filterIntro,
      'replySetting:评论关键词过滤',
    ]),
  ],
  .dynSetting: [
    MxSettingGroupSpec('显示与提醒', [
      SettingBoxKey.checkDynamic,
      'dynSetting:动态展示',
      SettingBoxKey.showDynInteraction,
      SettingBoxKey.showDynActionBar,
      SettingBoxKey.showDynDispute,
    ]),
    MxSettingGroupSpec('过滤与发布', [
      'dynSetting:动态关键词过滤',
      SettingBoxKey.antiGoodsDyn,
      SettingBoxKey.enableCreateDynAntifraud,
    ]),
  ],
  .dmSetting: [
    MxSettingGroupSpec('显示与交互', [
      SettingBoxKey.enableShowDanmaku,
      'dmSetting:弹幕行高',
      SettingBoxKey.showVipDanmaku,
      SettingBoxKey.mergeDanmaku,
      SettingBoxKey.danmakuSmartFold,
      SettingBoxKey.danmakuFeaturedOnly,
      SettingBoxKey.enableTapDm,
      'dmSetting:同类弹幕屏蔽',
    ]),
  ],
  .privacySetting: [
    MxSettingGroupSpec('本地观影统计', [
      'privacySetting:观影统计',
      SettingBoxKey.watchStatsEnabled,
    ]),
    MxSettingGroupSpec('账号与隐私', [
      'privacySetting:黑名单管理',
      'privacySetting:了解账号模式',
      'privacySetting:buvid设置',
    ]),
  ],
};

const _additionalRestartKeys = {
  'extraSetting:最大缓存大小',
};

bool settingNeedsRestart(SettingType type, SettingsModel model) {
  final flagged = switch (model) {
    SwitchModel(:final needReboot) => needReboot,
    SplitModel(:final switchModel) => switchModel.needReboot,
    _ => false,
  };
  return flagged || _additionalRestartKeys.contains(settingKey(type, model));
}

List<MxSettingGroup> groupSettings(
  SettingType type,
  Iterable<SettingsModel> items,
) {
  final remaining = <String, List<SettingsModel>>{};
  for (final item in items) {
    (remaining[settingKey(type, item)] ??= []).add(item);
  }
  final groups = <MxSettingGroup>[];
  for (final spec in settingLayout[type] ?? const <MxSettingGroupSpec>[]) {
    final rows = [for (final key in spec.keys) ...?remaining.remove(key)];
    if (rows.isNotEmpty) groups.add((spec: spec, items: rows));
  }
  if (remaining.isNotEmpty) {
    groups.add((
      spec: const MxSettingGroupSpec('更多选项', []),
      items: remaining.values.expand((items) => items).toList(),
    ));
  }
  return groups;
}
