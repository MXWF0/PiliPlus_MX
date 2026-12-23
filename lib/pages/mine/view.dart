import 'dart:async';

import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/player_bar.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart'
    show ToolbarWallpaper;
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/mine_tab_type.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/home/view.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/pages/mine/widgets/fav_item.dart';
import 'package:PiliPlus/pages/mine/widgets/history_item.dart';
import 'package:PiliPlus/pages/mine/widgets/later_item.dart';
import 'package:PiliPlus/pages/mine/widgets/sub_item.dart';
import 'package:PiliPlus/utils/bili_utils.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class MinePage extends StatefulWidget {
  const MinePage({super.key, this.showBackBtn = false});

  final bool showBackBtn;

  @override
  State<MinePage> createState() => _MediaPageState();
}

class _MediaPageState extends CommonPageState<MinePage>
    with AutomaticKeepAliveClientMixin {
  final MineController controller = Get.putOrFind(MineController.new);
  late final MainController _mainController = Get.find<MainController>();
  late ThemeData theme;
  final _pendingRefreshes = <MineRefreshMixin, VoidCallback>{};
  final ValueNotifier<double> _headerProgress = ValueNotifier(0.0);

  @override
  bool get wantKeepAlive => true;

  bool get checkPage =>
      _mainController.navigationBars[0] != NavigationBarType.mine &&
      _mainController.selectedIndex.value == 0;

  @override
  bool onNotificationType1(ScrollNotification notification) {
    if (checkPage) {
      return false;
    }
    return super.onNotificationType1(notification);
  }

  @override
  bool onNotificationType2(ScrollNotification notification) {
    if (checkPage) {
      return false;
    }
    return super.onNotificationType2(notification);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    theme = Theme.of(context);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      final next = (notification.metrics.pixels / 32.0).clamp(0.0, 1.0);
      if ((_headerProgress.value - next).abs() > 0.002) {
        _headerProgress.value = next;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    MxConfigScope.watch(context, .feeds);
    MxConfigScope.watch(context, .comments);
    final secondary = theme.colorScheme.secondary;
    final topPadding = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: Material(
            type: .transparency,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: refreshIndicator(
                onRefresh: controller.onRefresh,
                child: onBuild(
                  ListView(
                    padding: EdgeInsets.fromLTRB(0, topPadding + 60, 0, 150),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      _buildUserInfo(theme, secondary),
                      _buildActions(secondary),
                      for (final tab in controller.mineTabs)
                        switch (tab) {
                          .favorite => Obx(_buildFav),
                          .history => Obx(_buildHistory),
                          .later => Obx(_buildLater),
                          .sub => Obx(_buildSub),
                        },
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topPadding + 56,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                bottom: -28,
                child: IgnorePointer(
                  child: MxProgressiveBlurBackdrop(
                    progressListenable: _headerProgress,
                    hasWallpaper: ToolbarWallpaper.isVisible(context),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: topPadding),
                child: Align(
                  alignment: Alignment.center,
                  child: _buildHeaderActions,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActions(Color primary) {
    return Row(
      mainAxisAlignment: .spaceEvenly,
      children: [
        for (final (:icon, :route, :collection) in MineController.shortcuts)
          Flexible(
            child: InkWell(
              onTap: () {
                if (collection == null) {
                  Get.toNamed(route);
                } else if (controller.isLogin) {
                  Get.toNamed(route);
                }
              },
              borderRadius: Style.mdRadius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 80),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Column(
                    spacing: 6,
                    mainAxisSize: .min,
                    mainAxisAlignment: .center,
                    children: [
                      Icon(icon, color: primary),
                      DefaultTextStyle.merge(
                        style: const TextStyle(fontSize: 13),
                        child: collection == null
                            ? const Text('离线缓存')
                            : Text(collection.label),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget get _buildHeaderActions {
    return PlayerBar(
      left: widget.showBackBtn
          ? const Padding(
              padding: EdgeInsets.only(left: 12),
              child: MxBackIsland(),
            )
          : const SizedBox.shrink(),
      right: MxCoverActions(
        child: Row(
          spacing: 8,
          mainAxisSize: .min,
          children: [
            if (!_mainController.hasHome) ...[
              MxCircleIsland(
                tooltip: '搜索',
                onPressed: () => Get.toNamed('/search'),
                icon: const Icon(Icons.search),
              ),
              msgBadge(_mainController),
            ],
            MxCapsuleIsland(
              children: [
                if (Pref.saveReply && GStorage.reply != null)
                  MxIslandAction(
                    tooltip: '评论记录',
                    onPressed: () => Get.toNamed('/myReply'),
                    icon: const Icon(Icons.message_outlined),
                  ),
                Obx(
                  () {
                    final anonymity = MineController.anonymity.value;
                    return MxIslandAction(
                      tooltip: "${anonymity ? '退出' : '进入'}无痕模式",
                      onPressed: MineController.onChangeAnonymity,
                      icon: anonymity
                          ? const Icon(MdiIcons.incognito)
                          : const Icon(MdiIcons.incognitoOff),
                    );
                  },
                ),
                MxIslandAction(
                  tooltip: '切换账号',
                  onPressed: () =>
                      LoginPageController.switchAccountDialog(context),
                  icon: const Icon(Icons.switch_account_outlined),
                ),
                Obx(
                  () => MxIslandAction(
                    tooltip: '切换至${controller.nextThemeType.label}主题',
                    onPressed: controller.onChangeTheme,
                    icon: controller.themeType.value.icon,
                  ),
                ),
              ],
            ),
            MxCircleIsland(
              tooltip: '设置',
              onPressed: () =>
                  Get.toNamed('/setting', preventDuplicates: false),
              icon: const Icon(Icons.settings_outlined),
            ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildUserInfo(ThemeData theme, Color secondary) {
    final style = TextStyle(
      fontSize: theme.textTheme.titleMedium!.fontSize,
      fontWeight: FontWeight.bold,
    );
    final labelStyle = theme.textTheme.labelMedium!.copyWith(
      color: theme.colorScheme.outline,
    );
    final coinLabelStyle = TextStyle(
      fontSize: theme.textTheme.labelMedium!.fontSize,
      color: theme.colorScheme.outline,
    );
    final coinValStyle = TextStyle(
      fontSize: theme.textTheme.labelMedium!.fontSize,
      fontWeight: FontWeight.bold,
      color: secondary,
    );
    return Obx(() {
      final userInfo = controller.userInfo.value;
      final levelInfo = userInfo.levelInfo;
      final nextExp = levelInfo?.nextExp;
      final experience = nextExp == null || nextExp <= 0
          ? 0.0
          : ((levelInfo?.currentExp ?? 0) / nextExp).clamp(0.0, 1.0);
      final isVip = userInfo.vipStatus != null && userInfo.vipStatus! > 0;
      final userStat = controller.userStat.value;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: .opaque,
            onTap: controller.onLogin,
            onLongPress: () {
              Feedback.forLongPress(context);
              controller.onLogin(true);
            },
            onSecondaryTap: PlatformUtils.isMobile
                ? null
                : () => controller.onLogin(true),
            child: Row(
              mainAxisSize: .min,
              children: [
                const SizedBox(width: 20),
                userInfo.face != null
                    ? Stack(
                        clipBehavior: .none,
                        children: [
                          NetworkImgLayer(
                            src: userInfo.face,
                            type: .avatar,
                            width: 55,
                            height: 55,
                          ),
                          if (isVip)
                            Positioned(
                              right: -1,
                              bottom: -2,
                              child: SvgPicture.asset(
                                Assets.vipIcon,
                                height: 19,
                                semanticsLabel: "大会员",
                              ),
                            ),
                        ],
                      )
                    : ClipOval(
                        child: Image.asset(
                          width: 55,
                          height: 55,
                          cacheHeight: 55.cacheSize(context),
                          Assets.avatarPlaceHolder,
                          semanticLabel: "默认头像",
                        ),
                      ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: .min,
                    mainAxisAlignment: .center,
                    crossAxisAlignment: .start,
                    children: [
                      Row(
                        spacing: 6,
                        children: [
                          Flexible(
                            child: Text(
                              userInfo.uname ?? '点击登录',
                              style: theme.textTheme.titleMedium!.copyWith(
                                height: 1,
                                color: isVip && userInfo.vipType == 2
                                    ? theme.colorScheme.vipColor
                                    : null,
                              ),
                              maxLines: 1,
                              overflow: .ellipsis,
                            ),
                          ),
                          BiliUtils.levelPicture(
                            levelInfo?.currentLevel ?? 0,
                            isSeniorMember: userInfo.isSeniorMember == 1,
                            height: 10,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '硬币 ',
                              style: coinLabelStyle,
                            ),
                            TextSpan(
                              text: userInfo.money?.toString() ?? '-',
                              style: coinValStyle,
                            ),
                            TextSpan(
                              text: "      经验 ",
                              style: coinLabelStyle,
                            ),
                            TextSpan(
                              text: levelInfo?.currentExp?.toString() ?? '-',
                              style: coinValStyle,
                            ),
                            TextSpan(
                              text: "/${levelInfo?.nextExp ?? '-'}",
                              style: coinLabelStyle,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 225),
                        child: LinearProgressIndicator(
                          minHeight: 2.25,
                          value: experience,
                          backgroundColor: theme.colorScheme.outline.withValues(
                            alpha: 0.4,
                          ),
                          valueColor: AlwaysStoppedAnimation<Color>(secondary),
                          stopIndicatorColor: Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: .spaceEvenly,
            children: [
              _btn(
                count: userStat.dynamicCount,
                countStyle: style,
                name: '动态',
                labelStyle: labelStyle,
                onTap: () => controller.push('memberDynamics'),
              ),
              _btn(
                count: userStat.following,
                countStyle: style,
                name: '关注',
                labelStyle: labelStyle,
                onTap: () => controller.push('follow'),
              ),
              _btn(
                count: userStat.follower,
                countStyle: style,
                name: '粉丝',
                labelStyle: labelStyle,
                onTap: () => controller.push('fan'),
              ),
            ],
          ),
        ],
      );
    });
  }

  Widget _btn({
    required int? count,
    required TextStyle countStyle,
    required String name,
    required TextStyle? labelStyle,
    required VoidCallback onTap,
  }) {
    return Flexible(
      child: InkWell(
        onTap: onTap,
        borderRadius: Style.mdRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 80),
          child: AspectRatio(
            aspectRatio: 1,
            child: Column(
              spacing: 4,
              mainAxisSize: .min,
              mainAxisAlignment: .center,
              children: [
                Text(
                  count?.toString() ?? '-',
                  style: countStyle,
                ),
                Text(
                  name,
                  style: labelStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _autoRefresh(MineRefreshMixin tabCtr) {
    if (!mounted || !controller.isLogin) return;
    _pendingRefreshes.remove(tabCtr)?.call();
    void schedule(Duration delay) {
      final timer = Timer(delay, () {
        _pendingRefreshes.remove(tabCtr);
        if (mounted && controller.isLogin) tabCtr.onRefresh(isManual: false);
      });
      _pendingRefreshes[tabCtr] = timer.cancel;
    }

    final secondary = ModalRoute.of(context)?.secondaryAnimation;
    if (secondary == null || secondary.isDismissed) {
      schedule(const Duration(milliseconds: 150));
      return;
    }
    // Keep the original card in place until its reverse flight has landed.
    void refreshAfterReturn(AnimationStatus status) {
      if (status != .dismissed) return;
      secondary.removeStatusListener(refreshAfterReturn);
      schedule(Duration.zero);
    }

    secondary.addStatusListener(refreshAfterReturn);
    _pendingRefreshes[tabCtr] = () =>
        secondary.removeStatusListener(refreshAfterReturn);
  }

  @override
  void dispose() {
    _headerProgress.dispose();
    for (final cancel in _pendingRefreshes.values) {
      cancel();
    }
    super.dispose();
  }

  Widget _buildFav() {
    return _buildTab(
      .favorite,
      controller.favCtr!,
      itemBuilder: (element) => FavFolderItem(
        item: element,
        onPop: () => _autoRefresh(controller.favCtr!),
      ),
      detailRoute: '/fav',
    );
  }

  Widget _buildHistory() {
    return _buildTab(
      .history,
      controller.historyCtr!,
      itemBuilder: (element) => MineHistoryItem(
        item: element,
        isMineActive: () =>
            controller.isLogin &&
            (widget.showBackBtn ||
                _mainController.navigationBars[_mainController
                        .selectedIndex
                        .value] ==
                    NavigationBarType.mine),
        onPop: () => _autoRefresh(controller.historyCtr!),
      ),
      detailRoute: '/history',
    );
  }

  Widget _buildLater() {
    return _buildTab(
      .later,
      controller.laterCtr!,
      itemBuilder: (element) => MineLaterItem(
        item: element,
        playlistCount: controller.laterCtr!.count,
        onPop: () => _autoRefresh(controller.laterCtr!),
      ),
      detailRoute: '/later',
    );
  }

  Widget _buildSub() {
    return _buildTab(
      .sub,
      controller.subCtr!,
      itemBuilder: (element) => MineSubItem(
        item: element,
        onPop: () => _autoRefresh(controller.subCtr!),
      ),
      detailRoute: '/subscription',
    );
  }

  Widget _buildTab<R, T>(
    MineTabType tab,
    MineRefreshMixin<R, T> tabCtr, {
    required Widget Function(T element) itemBuilder,
    required String detailRoute,
  }) {
    final Widget child;
    switch (tabCtr.loadingState.value) {
      case Loading():
        return const SizedBox.shrink();
      case Success(:final response):
        if (response == null || response.isEmpty) {
          return const SizedBox.shrink();
        }
        final indices = {
          for (var index = 0; index < response.length; index++)
            ValueKey(tabCtr.itemKey(response[index])): index,
        };
        child = SizedBox(
          height: 180,
          child: ListView.separated(
            itemCount: response.length,
            controller: tabCtr.scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const .only(left: 20, top: 10, right: 20),
            findItemIndexCallback: (key) => indices[key],
            itemBuilder: (context, index) {
              if (index == response.length - 1) {
                tabCtr.onLoadMore();
              }
              final item = response[index];
              return SizedBox(
                key: ValueKey(tabCtr.itemKey(item)),
                width: 180,
                child: itemBuilder(item),
              );
            },
            scrollDirection: .horizontal,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
          ),
        );
      case Error(:final errMsg):
        if (errMsg == null) return const SizedBox.shrink();
        child = SizedBox(
          height: 160,
          child: Center(child: Text(errMsg, textAlign: .center)),
        );
    }
    final secondary = theme.colorScheme.secondary;
    return Column(
      children: [
        Divider(
          height: 20,
          color: theme.colorScheme.outline.withValues(alpha: 0.1),
        ),
        ListTile(
          dense: true,
          onTap: () => Get.toNamed<void>(
            detailRoute,
          )?.whenComplete(() => _autoRefresh(tabCtr)),
          title: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Row(
              spacing: 8,
              children: [
                Flexible(
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(fontSize: 16, fontWeight: .bold),
                    child: Text(tab.label, maxLines: 1, overflow: .ellipsis),
                  ),
                ),
                if (tabCtr.count != null)
                  Text(
                    '${tabCtr.count}',
                    style: TextStyle(color: secondary),
                  ),
                Icon(Icons.arrow_forward_ios, size: 18, color: secondary),
              ],
            ),
          ),
          trailing: IconButton(
            tooltip: '刷新',
            onPressed: tabCtr.onRefresh,
            icon: const Icon(Icons.refresh, size: 20),
          ),
        ),
        child,
      ],
    );
  }
}
