import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart'
    show ToolbarWallpaper;
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/dynamic/dynamics_type.dart';
import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/models/dynamics/up.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/mx_tab_backdrop.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/dynamics/widgets/up_panel.dart';
import 'package:PiliPlus/pages/dynamics_create/view.dart';
import 'package:PiliPlus/pages/dynamics_tab/view.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart' hide DraggableScrollableSheet;

class DynamicsPage extends StatefulWidget {
  const DynamicsPage({super.key});

  @override
  State<DynamicsPage> createState() => _DynamicsPageState();
}

class _DynamicsPageState extends CommonPageState<DynamicsPage>
    with AutomaticKeepAliveClientMixin {
  final _dynamicsController = Get.putOrFind(DynamicsController.new);
  UpPanelPosition get upPanelPosition => _dynamicsController.upPanelPosition;
  late final MainController _mainController = Get.find<MainController>();
  final ValueNotifier<double> _headerProgress = ValueNotifier(0.0);
  late final _tabs = _dynamicsController.tabController;
  late final _tabAnimation = _tabs.animation!;
  final Map<int, double> _tabProgress = {};
  double _upPanelProgress = 0.0;
  bool _headerUpdatePending = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_updateHeaderProgress);
    _tabAnimation.addListener(_updateHeaderProgress);
  }

  void _updateHeaderProgress() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (!_headerUpdatePending) {
        _headerUpdatePending = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          _headerUpdatePending = false;
          if (mounted) _updateHeaderProgress();
        });
      }
      return;
    }
    final currentTab = tabBackdropProgress(
      _tabs,
      (index) => _tabProgress[index] ?? 0.0,
    );
    final isFixedSide =
        upPanelPosition == UpPanelPosition.leftFixed ||
        upPanelPosition == UpPanelPosition.rightFixed;
    final next = isFixedSide
        ? math.max(currentTab, _upPanelProgress)
        : currentTab;
    if ((_headerProgress.value - next).abs() > 0.002) {
      _headerProgress.value = next;
    }
  }

  bool _onTabScroll(int index, ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      final next = (metrics.pixels / 32.0).clamp(0.0, 1.0);
      if (((_tabProgress[index] ?? 0.0) - next).abs() > 0.002) {
        _tabProgress[index] = next;
        _updateHeaderProgress();
      }
    }
    return false;
  }

  @override
  void dispose() {
    _tabAnimation.removeListener(_updateHeaderProgress);
    _tabs.removeListener(_updateHeaderProgress);
    _headerProgress.dispose();
    super.dispose();
  }

  Widget _drawerButton({bool end = false}) => Padding(
    padding: EdgeInsetsDirectional.only(
      start: end ? 4 : 12,
      end: end ? 12 : 4,
    ),
    child: Builder(
      builder: (btnContext) => MxCircleIsland(
        size: 36,
        tooltip: MaterialLocalizations.of(btnContext).openAppDrawerTooltip,
        icon: const Icon(Icons.menu, size: 19),
        onPressed: () {
          final scaffold = Scaffold.of(btnContext);
          if (end) {
            scaffold.openEndDrawer();
          } else {
            scaffold.openDrawer();
          }
        },
      ),
    ),
  );

  Widget _createDynamicBtn(ColorScheme colorScheme, {bool isRight = true}) =>
      Padding(
        padding: isRight ? const .only(right: 16) : const .only(left: 16),
        child: MxCircleIsland(
          size: 36,
          tooltip: '发布动态',
          foregroundColor: colorScheme.primary,
          onPressed: () => CreateDynPanel.onCreateDyn(context),
          icon: const Icon(Icons.add, size: 19),
        ),
      );

  Widget upPanelPart(ColorScheme colorScheme) {
    final isTop = upPanelPosition == .top;
    final needBg = upPanelPosition.index > 2;
    return Material(
      type: needBg ? .canvas : .transparency,
      color: needBg ? colorScheme.surface : null,
      child: SizedBox(
        width: isTop ? null : 64,
        height: isTop ? UpPanel.topHeight : null,
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if ((upPanelPosition == UpPanelPosition.leftFixed ||
                    upPanelPosition == UpPanelPosition.rightFixed) &&
                notification.depth == 0 &&
                notification.metrics.axis == Axis.vertical) {
              final next = (notification.metrics.pixels / 32.0).clamp(0.0, 1.0);
              if ((_upPanelProgress - next).abs() > 0.002) {
                _upPanelProgress = next;
                _updateHeaderProgress();
              }
            }
            if (notification is ScrollEndNotification) {
              final metrics = notification.metrics;
              if (metrics.pixels >= metrics.maxScrollExtent - 300) {
                _dynamicsController.onLoadMore();
              }
            }
            return false;
          },
          child: Obx(
            () => _buildUpPanel(_dynamicsController.loadingState.value),
          ),
        ),
      ),
    );
  }

  Widget _buildUpPanel(LoadingState<FollowUpModel> upState) {
    return switch (upState) {
      Loading() => const SizedBox.shrink(),
      Success(:final response) => UpPanel(
        upData: response,
        dynamicsController: _dynamicsController,
      ),
      Error() => Center(
        child: IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: _dynamicsController.onReload,
        ),
      ),
    };
  }

  bool get checkPage =>
      _mainController.navigationBars[0] != .dynamics &&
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
  Widget build(BuildContext context) {
    super.build(context);
    MxConfigScope.watch(context, .feeds);
    final colorScheme = ColorScheme.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;

    Widget? drawer;
    Widget? endDrawer;

    Widget? leading;
    Widget actions;

    Widget child = tabBarView(
      controller: _dynamicsController.tabController,
      children: [
        for (final (index, e) in DynamicsTabType.values.indexed)
          NotificationListener<ScrollMetricsNotification>(
            onNotification: (notification) =>
                _onTabScroll(index, notification.metrics, notification.depth),
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) =>
                  _onTabScroll(index, notification.metrics, notification.depth),
              child: DynamicsTabPage(dynamicsType: e),
            ),
          ),
      ],
    );

    switch (upPanelPosition) {
      case .top:
        child = Column(
          children: [
            Padding(
              padding: EdgeInsets.only(top: topPadding + 50),
              child: upPanelPart(colorScheme),
            ),
            Expanded(child: child),
          ],
        );
        actions = _createDynamicBtn(colorScheme);
      case .leftFixed:
        child = Row(
          children: [
            upPanelPart(colorScheme),
            Expanded(child: child),
          ],
        );
        actions = _createDynamicBtn(colorScheme);
      case .rightFixed:
        child = Row(
          children: [
            Expanded(child: child),
            upPanelPart(colorScheme),
          ],
        );
        actions = _createDynamicBtn(colorScheme);
      case .leftDrawer:
        drawer = upPanelPart(colorScheme);
        actions = _createDynamicBtn(colorScheme);
        leading = _drawerButton();
      case .rightDrawer:
        endDrawer = upPanelPart(colorScheme);
        leading = _createDynamicBtn(colorScheme, isRight: false);
        actions = _drawerButton(end: true);
    }

    return Scaffold(
      primary: false,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(topPadding + 50),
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
                child: Row(
                  children: [
                    ?leading,
                    Expanded(
                      child: TabBar(
                        dividerHeight: 0,
                        isScrollable: true,
                        tabAlignment: .start,
                        dividerColor: Colors.transparent,
                        labelColor: colorScheme.primary,
                        indicatorColor: colorScheme.primary,
                        controller: _dynamicsController.tabController,
                        unselectedLabelColor: colorScheme.onSurface,
                        labelStyle:
                            TabBarTheme.of(context).labelStyle
                                ?.copyWith(fontSize: 13) ??
                            const TextStyle(fontSize: 13),
                        tabs: DynamicsTabType.values
                            .map((e) => Tab(text: e.label))
                            .toList(),
                        onTap: (index) {
                          if (!_dynamicsController
                              .tabController
                              .indexIsChanging) {
                            _dynamicsController.animateToTop();
                          }
                        },
                      ),
                    ),
                    actions,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      drawer: drawer,
      endDrawer: endDrawer,
      body: onBuild(child),
    );
  }
}
