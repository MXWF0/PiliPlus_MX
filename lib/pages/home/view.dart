import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/scroll_intent.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/custom_height_widget.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/feeds/recommendation_rules_sheet.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/home/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/router/search_expansion.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends CommonPageState<HomePage>
    with AutomaticKeepAliveClientMixin {
  late ColorScheme _colorScheme;
  final _homeController = Get.putOrFind(HomeController.new);
  final _mainController = Get.find<MainController>();
  final _searchCapsuleKey = GlobalKey();
  final _searchIconKey = GlobalKey();
  final _searchPromptKey = GlobalKey();

  @override
  bool get restoreBarsOnTickerResume => false;

  @override
  bool get needsCorrection {
    if (!_homeController.hideTopBar) return false;
    if (_mainController.useSideBar || !MediaQuery.isPortraitOf(context)) {
      return false;
    }
    if (!AdvancedMaterials.isEnabled(context)) return true;
    final index = _homeController.tabController.index;
    if (index < 0 || index >= _homeController.tabs.length) return false;
    return !_underlaps(_homeController.tabs[index]);
  }

  static bool _underlaps(HomeTabType tab) => switch (tab) {
    .rcmd || .hot || .bangumi || .cinema => true,
    .live || .rank => false,
  };

  late int _activeTab;
  final _navigation = MxConfigBus.instance.revision(.navigation);

  @override
  void initState() {
    super.initState();
    _activeTab = _homeController.tabController.index;
    _homeController.tabController.addListener(_restoreBarsOnTabChange);
    _navigation.addListener(_updateNavigation);
  }

  void _updateNavigation() {
    final before = _homeController.tabController;
    _homeController.updateNavigation();
    final after = _homeController.tabController;
    if (!identical(before, after)) {
      _activeTab = after.index;
      after.addListener(_restoreBarsOnTabChange);
    }
    setState(() {});
  }

  void _restoreBarsOnTabChange() {
    final index = _homeController.tabController.index;
    if (index == _activeTab) return;
    setState(() => _activeTab = index);
    _mainController.restoreBars();
  }

  @override
  void dispose() {
    _navigation.removeListener(_updateNavigation);
    _homeController.tabController.removeListener(_restoreBarsOnTabChange);
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _colorScheme = ColorScheme.of(context);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    MxConfigScope.watch(context, .recommendationRules);
    final tabs = _homeController.tabs;
    final showFilter =
        tabs.isNotEmpty &&
        tabs[_activeTab] == .rcmd &&
        Pref.recommendationRules.showShortcut;
    final filterAction = showFilter
        ? IconButton(
            tooltip: '个性推荐筛选',
            icon: const Icon(Icons.tune, size: 21),
            onPressed: () => showRecommendationRules(context),
          )
        : null;
    Widget tabBar;
    if (tabs.length > 1) {
      tabBar = Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: SizedBox(
          height: 42,
          width: double.infinity,
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                  controller: _homeController.tabController,
                  tabs: _homeController.tabs
                      .map((e) => Tab(text: e.label))
                      .toList(),
                  isScrollable: true,
                  dividerColor: Colors.transparent,
                  dividerHeight: 0,
                  splashBorderRadius: Style.mdRadius,
                  tabAlignment: TabAlignment.center,
                  unselectedLabelColor:
                      _colorScheme.brightness == Brightness.light
                      ? const Color(0xff606060)
                      : const Color(0xffbcbcbc),
                  labelStyle: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  unselectedLabelStyle: Theme.of(context).textTheme.titleSmall,
                  onTap: (_) {
                    feedBack();
                    if (!_homeController.tabController.indexIsChanging) {
                      _homeController.animateToTop();
                    }
                  },
                ),
              ),
              ?filterAction,
            ],
          ),
        ),
      );
    } else if (filterAction != null) {
      tabBar = SizedBox(
        height: 46,
        child: Align(alignment: .centerRight, child: filterAction),
      );
    } else {
      tabBar = const SizedBox(height: 6);
    }
    final pages = tabs.map((e) => e.page).toList();
    final underlaps = {
      for (final (index, tab) in tabs.indexed)
        if (_underlaps(tab)) index,
    };
    final leadingSpaces = {
      for (final (index, tab) in tabs.indexed)
        if (tab == HomeTabType.rcmd) index: Style.cardSpace,
    };
    final tabExtent = tabs.length > 1 || showFilter ? 46.0 : 6.0;
    final topPadding = MediaQuery.paddingOf(context).top;
    final showToolbar =
        !_mainController.useSideBar && MediaQuery.isPortraitOf(context);
    final topBar = showToolbar ? _topBarContent() : null;
    final animate = topBar != null && _homeController.hideTopBar;
    final animatedTopBar = animate ? RepaintBoundary(child: topBar) : null;
    Widget toolbar(Widget? bar) => Padding(
      padding: EdgeInsets.only(top: topPadding),
      child: Column(children: [?bar, tabBar]),
    );
    return onBuild(
      ScrollUnderToolbar(
        key: ValueKey(_homeController.tabController),
        extent: topPadding + (showToolbar ? Style.topBarHeight : 0) + tabExtent,
        controller: _homeController.tabController,
        pages: pages,
        underlaps: underlaps,
        leadingSpaces: leadingSpaces,
        keepBackdropAtTop: true,
        toolbar: toolbar(topBar),
        toolbarAtOffset: animatedTopBar != null
            ? (offset) => toolbar(_offsetTopBar(animatedTopBar, offset))
            : null,
        animateOffset: animate ? _animateTopBarOffset : null,
      ),
    );
  }

  Widget _topBarContent() {
    const padding = EdgeInsets.fromLTRB(14, 4, 14, 0);
    final child = Row(
      children: [
        searchBar(),
        const SizedBox(width: 8),
        msgBadge(_mainController, homeToolbar: true),
        userAvatar(
          homeToolbar: true,
          colorScheme: _colorScheme,
          mainController: _mainController,
          onTap: () {
            if (ModalRoute.of(context)?.isCurrent != true) return;
            final account = Accounts.main;
            if (account.isLogin) {
              Get.toNamed('/member?mid=${account.mid}');
            } else {
              Get.toNamed('/loginPage');
            }
          },
        ),
      ],
    );
    return SizedBox(
      height: Style.topBarHeight,
      child: Padding(padding: padding, child: child),
    );
  }

  Widget _animateTopBarOffset(Widget Function(double offset) builder) {
    Widget slide(double offset, {required bool animate}) {
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: offset, end: offset),
        duration: animate && !MediaQuery.disableAnimationsOf(context)
            ? ScrollVisibility.duration
            : Duration.zero,
        curve: ScrollVisibility.curve,
        builder: (_, value, _) => builder(value),
      );
    }

    if (_homeController.hideTopBar) {
      if (_mainController.barOffset case final barOffset?) {
        return Obx(
          () => slide(
            barOffset.value,
            animate: _mainController.bottomBarSettling.value,
          ),
        );
      }
      if (_homeController.showTopBar case final showTopBar?) {
        return Obx(
          () => slide(showTopBar.value ? 0 : Style.topBarHeight, animate: true),
        );
      }
    }
    return builder(0);
  }

  Widget _offsetTopBar(Widget content, double offset) => IgnorePointer(
    ignoring: offset > 0,
    child: ExcludeSemantics(
      excluding: offset > 0,
      child: ClipRect(
        child: CustomHeightWidget(
          offset: Offset(0, -offset),
          height: Style.topBarHeight - offset,
          child: content,
        ),
      ),
    ),
  );

  Widget searchBar() {
    final foreground = _HomeToolbarControl.foreground(_colorScheme);
    return Expanded(
      child: _HomeToolbarControl(
        visualKey: _searchCapsuleKey,
        onTap: _openSearch,
        child: Row(
          children: [
            const SizedBox(width: 13),
            Icon(
              MdiIcons.magnify,
              key: _searchIconKey,
              size: 18,
              color: foreground,
              semanticLabel: '搜索',
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                '搜索视频、UP主',
                key: _searchPromptKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: foreground),
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }

  void _openSearch() {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final source = _searchCapsuleKey.currentContext;
    final immediate =
        MediaQuery.disableAnimationsOf(context) ||
        (Pref.pageTransition == Transition.noTransition &&
            !Pref.layeredPageTransition &&
            !Pref.coverPageTransition);
    SearchExpansion? expansion;
    if (source != null && !immediate && source.widget is Material) {
      final material = source.widget as Material;
      final theme = Theme.of(source);
      expansion = SearchExpansion.capture(
        context: source,
        barKey: _searchCapsuleKey,
        promptKey: _searchPromptKey,
        iconKey: _searchIconKey,
        color: Color.alphaBlend(
          material.color ?? theme.canvasColor,
          theme.canvasColor,
        ),
        iconColor: _HomeToolbarControl.foreground(_colorScheme),
        iconData: MdiIcons.magnify,
        sourceBorder: switch (material.shape) {
          StadiumBorder(:final side) => side,
          _ => null,
        },
      );
    }
    Get.toNamed(
      '/search',
      arguments: immediate ? SearchOpening.immediate : expansion,
      parameters: _homeController.enableSearchWord
          ? {'hintText': _homeController.defaultSearch.value}
          : null,
    );
  }
}

class _HomeToolbarControl extends StatelessWidget {
  const _HomeToolbarControl({
    required this.child,
    required this.onTap,
    this.circular = false,
    this.borderWidth = 1,
    this.visualKey,
    this.tooltip,
  });

  static const diameter = 40.0;
  static const touchSize = 48.0;

  static Color foreground(ColorScheme scheme) =>
      scheme.brightness == Brightness.light
      ? const Color(0xff686868)
      : const Color(0xffbcbcbc);

  final Widget child;
  final VoidCallback onTap;
  final bool circular;
  final double borderWidth;
  final Key? visualKey;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.of(context);
    final light = scheme.brightness == Brightness.light;
    final glass = AdvancedMaterials.isEnabled(context);
    final fill = glass
        ? (light
                  ? Color.lerp(
                      Colors.white,
                      AdvancedMaterials.tint(scheme),
                      .06,
                    )!
                  : AdvancedMaterials.tint(scheme))
              .withValues(
                alpha: AdvancedMaterials.resolveOpacity(
                  light ? .22 : .18,
                  brightness: scheme.brightness,
                ),
              )
        : scheme.surfaceContainerHighest;
    final edge = BorderSide(
      color: glass
          ? Colors.white.withValues(alpha: light ? 1 : .28)
          : Colors.transparent,
      width: borderWidth,
    );
    final shape = circular
        ? CircleBorder(side: edge)
        : StadiumBorder(side: edge);
    const inset = (touchSize - diameter) / 2;

    final button = SizedBox(
      width: circular ? touchSize : null,
      height: touchSize,
      child: Material(
        type: .transparency,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: inset,
              horizontal: circular ? inset : 0,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(diameter / 2),
                boxShadow: glass
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: light ? .07 : .22,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Material(
                key: visualKey,
                color: fill,
                surfaceTintColor: Colors.transparent,
                shape: shape,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

Widget userAvatar({
  required ColorScheme colorScheme,
  required MainController mainController,
  VoidCallback? onTap,
  bool homeToolbar = false,
}) {
  final handleTap = onTap ?? mainController.toMinePage;
  return Semantics(
    label: '我的',
    child: Obx(() {
      if (!mainController.accountService.isLogin.value) {
        if (homeToolbar) {
          return _HomeToolbarControl(
            circular: true,
            tooltip: '点击登录',
            onTap: handleTap,
            child: Icon(
              Icons.person_rounded,
              size: 20,
              color: _HomeToolbarControl.foreground(colorScheme),
            ),
          );
        }
        return SizedBox(
          width: 38,
          height: 38,
          child: IconButton(
            tooltip: '点击登录',
            style: IconButton.styleFrom(
              padding: .zero,
              backgroundColor: colorScheme.onInverseSurface,
            ),
            onPressed: handleTap,
            icon: Icon(
              Icons.person_rounded,
              size: 22,
              color: colorScheme.primary,
            ),
          ),
        );
      }

      final size = homeToolbar ? _HomeToolbarControl.diameter : 34.0;
      final avatar = NetworkImgLayer(
        type: .avatar,
        width: size,
        height: size,
        src: mainController.accountService.face.value,
      );
      return Stack(
        clipBehavior: .none,
        children: [
          if (homeToolbar)
            _HomeToolbarControl(
              circular: true,
              borderWidth: 1.25,
              onTap: handleTap,
              child: avatar,
            )
          else ...[
            Builder(
              builder: (context) => DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: AdvancedMaterials.isEnabled(context)
                    ? BoxDecoration(
                        shape: .circle,
                        border: Border.fromBorderSide(
                          AdvancedMaterials.glassBorderSide(
                            colorScheme.brightness,
                          ),
                        ),
                      )
                    : const BoxDecoration(),
                child: avatar,
              ),
            ),
            Positioned.fill(
              child: Material(
                type: .transparency,
                child: InkWell(
                  onTap: handleTap,
                  splashColor: colorScheme.primaryContainer.withValues(
                    alpha: .3,
                  ),
                  customBorder: const CircleBorder(),
                ),
              ),
            ),
          ],
          Positioned(
            right: homeToolbar ? 2 : -2,
            bottom: homeToolbar ? 2 : -2,
            child: Obx(
              () => MineController.anonymity.value
                  ? IgnorePointer(
                      child: Container(
                        padding: const .all(2),
                        decoration: BoxDecoration(
                          shape: .circle,
                          color: colorScheme.secondaryContainer,
                        ),
                        child: const Icon(size: 14, MdiIcons.incognito),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      );
    }),
  );
}

Widget msgBadge(MainController mainController, {bool homeToolbar = false}) {
  return Obx(
    () {
      if (mainController.accountService.isLogin.value) {
        final count = mainController.msgUnReadCount.value;
        final isNumBadge = mainController.msgBadgeMode == .number;
        void openMessages() {
          mainController
            ..clearUnreadMsg()
            ..lastCheckUnreadAt = DateTime.now().millisecondsSinceEpoch;
          Get.toNamed('/whisper');
        }

        final badge = Badge(
          isLabelVisible:
              mainController.msgBadgeMode != .hidden && count != null,
          alignment: isNumBadge
              ? const Alignment(0, -.85)
              : const Alignment(1, -.85),
          label: isNumBadge && count != null ? Text(count) : null,
          child: const Icon(Icons.notifications_none, size: 20),
        );
        if (homeToolbar) {
          return _HomeToolbarControl(
            circular: true,
            tooltip: '消息',
            onTap: openMessages,
            child: Builder(
              builder: (context) => IconTheme.merge(
                data: IconThemeData(
                  color: _HomeToolbarControl.foreground(
                    ColorScheme.of(context),
                  ),
                ),
                child: badge,
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(right: 4),
          child: MxCircleIsland(
            tooltip: '消息',
            onPressed: openMessages,
            icon: badge,
          ),
        );
      }
      return const SizedBox.shrink();
    },
  );
}
