import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

enum MxConfigDomain {
  navigation,
  feeds,
  recommendationRules,
  comments,
  search,
  network,
  player,
  downloads,
  stats,
  other,
}

class MxConfigBus {
  static final instance = MxConfigBus();

  final _revisions = {
    for (final domain in MxConfigDomain.values) domain: ValueNotifier(0),
  };

  ValueListenable<int> revision(MxConfigDomain domain) => _revisions[domain]!;

  static MxConfigDomain domainOf(String key) => switch (key) {
    SettingBoxKey.liquidGlass ||
    SettingBoxKey.advancedMaterials ||
    SettingBoxKey.enableMall ||
    SettingBoxKey.navContent ||
    SettingBoxKey.floatingNavHeight ||
    SettingBoxKey.floatingNavWidth ||
    SettingBoxKey.floatingNavBar ||
    SettingBoxKey.enableMYBar ||
    SettingBoxKey.useSideBar ||
    SettingBoxKey.hideSideBarLabel ||
    SettingBoxKey.optTabletNav ||
    SettingBoxKey.showTrayIcon ||
    SettingBoxKey.hideTopBar ||
    SettingBoxKey.hideBottomBar ||
    SettingBoxKey.barHideType ||
    SettingBoxKey.navBarSort ||
    SettingBoxKey.tabBarSort ||
    SettingBoxKey.mainTabBarView => .navigation,
    SettingBoxKey.showRefreshFAB ||
    SettingBoxKey.homeRefreshCount ||
    SettingBoxKey.legacyHomeVideoMenuActions ||
    SettingBoxKey.homeVideoMenuActions ||
    SettingBoxKey.dynamicsWaterfallFlow ||
    SettingBoxKey.dynamicsShowAllFollowedUp ||
    SettingBoxKey.expandDynLivePanel ||
    SettingBoxKey.showHotRcmd ||
    SettingBoxKey.showPgcTimeline ||
    SettingBoxKey.upPanelPosition ||
    SettingBoxKey.smallCardWidth ||
    SettingBoxKey.recommendCardWidth ||
    SettingBoxKey.mineTabs => .feeds,
    SettingBoxKey.personalRecommendationRules ||
    SettingBoxKey.minDurationForRcmd ||
    SettingBoxKey.minPlayForRcmd ||
    SettingBoxKey.minLikeRatioForRecommend ||
    SettingBoxKey.exemptFilterForFollowed ||
    SettingBoxKey.banWordForRecommend ||
    SettingBoxKey.banWordForZone ||
    SettingBoxKey.applyFilterToRelatedVideos => .recommendationRules,
    SettingBoxKey.saveReply || SettingBoxKey.antiGoodsReply => .comments,
    SettingBoxKey.anonymousSearch => .search,
    SettingBoxKey.CDNService ||
    SettingBoxKey.enableHttp2 ||
    SettingBoxKey.badCertificateCallback ||
    SettingBoxKey.retryCount ||
    SettingBoxKey.retryDelay ||
    SettingBoxKey.enableSystemProxy ||
    SettingBoxKey.systemProxyHost ||
    SettingBoxKey.systemProxyPort => .network,
    SettingBoxKey.hideBvid ||
    SettingBoxKey.hideAvid ||
    SettingBoxKey.autoSoftwareDecode ||
    SettingBoxKey.autoPlaybackLine ||
    SettingBoxKey.nextEpisodePrefetch ||
    SettingBoxKey.watchLaterVideoTouch ||
    SettingBoxKey.adaptiveVideoRefresh ||
    SettingBoxKey.hdrPreset ||
    SettingBoxKey.danmakuVariantRules ||
    SettingBoxKey.autoLiveCatchUp ||
    SettingBoxKey.subtitleDelay ||
    SettingBoxKey.subtitleSecondaryAbove ||
    SettingBoxKey.mergeDanmaku ||
    SettingBoxKey.danmakuSmartFold ||
    SettingBoxKey.danmakuFeaturedOnly ||
    SettingBoxKey.showFsScreenshotBtn ||
    SettingBoxKey.fullscreenBottomControls ||
    SettingBoxKey.fullscreenControlPositions ||
    SettingBoxKey.fullscreenQuickActions => .player,
    SettingBoxKey.downloadConcurrency ||
    SettingBoxKey.downloadWifiOnly ||
    SettingBoxKey.downloadRateLimit => .downloads,
    SettingBoxKey.watchStatsEnabled => .stats,
    _ => .other,
  };

  void notifyKey(String key) => _revisions[domainOf(key)]!.value++;

  void notifyAll() {
    for (final revision in _revisions.values) {
      revision.value++;
    }
  }
}

class MxConfigScope extends StatefulWidget {
  const MxConfigScope({super.key, required this.child});

  final Widget child;

  static void watch(BuildContext context, MxConfigDomain domain) {
    InheritedModel.inheritFrom<_ConfigRevisions>(context, aspect: domain);
  }

  @override
  State<MxConfigScope> createState() => _MxConfigScopeState();
}

class _MxConfigScopeState extends State<MxConfigScope> {
  final _bus = MxConfigBus.instance;
  late final _changes = Listenable.merge([
    for (final domain in MxConfigDomain.values) _bus.revision(domain),
  ]);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes,
    child: widget.child,
    builder: (context, child) => _ConfigRevisions(
      revisions: [
        for (final domain in MxConfigDomain.values) _bus.revision(domain).value,
      ],
      child: child!,
    ),
  );
}

class _ConfigRevisions extends InheritedModel<MxConfigDomain> {
  const _ConfigRevisions({required this.revisions, required super.child});

  final List<int> revisions;

  @override
  bool updateShouldNotify(_ConfigRevisions oldWidget) => true;

  @override
  bool updateShouldNotifyDependent(
    _ConfigRevisions oldWidget,
    Set<MxConfigDomain> dependencies,
  ) => dependencies.any(
    (domain) => revisions[domain.index] != oldWidget.revisions[domain.index],
  );
}
