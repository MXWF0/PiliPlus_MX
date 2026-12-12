import 'dart:async';
import 'dart:math';

import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/config/navigation_order.dart';
import 'package:PiliPlus/pages/common/common_controller.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:collection/collection.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class HomeController extends GetxController
    with GetTickerProviderStateMixin, ScrollOrRefreshMixin {
  late List<HomeTabType> tabs;
  late TabController tabController;

  RxBool? showTopBar;
  late bool hideTopBar;
  final _instantTop = true.obs;

  bool enableSearchWord = Pref.enableSearchWord;
  late final RxString defaultSearch = ''.obs;
  late int lateCheckSearchAt = 0;
  final _searchRevision = MxConfigBus.instance.revision(.search);

  ScrollOrRefreshMixin get controller => tabs[tabController.index].ctr();

  @override
  ScrollController get scrollController => controller.scrollController;

  AccountService accountService = Get.find<AccountService>();

  @override
  void onInit() {
    super.onInit();

    _configureTopBar();
    _searchRevision.addListener(_onSearchModeChanged);

    if (enableSearchWord) {
      lateCheckSearchAt = DateTime.now().millisecondsSinceEpoch;
      querySearchDefault();
    }

    setTabConfig();
  }

  @override
  Future<void> onRefresh() => controller.onRefresh();

  @override
  Future<void> showRefresh() => controller.showRefresh();

  void _configureTopBar() {
    hideTopBar = !Pref.useSideBar && Pref.hideTopBar;
    showTopBar = hideTopBar && Pref.barHideType == .instant
        ? _instantTop
        : null;
  }

  List<HomeTabType> _readTabs() => mxNavigationOrder(
    GStorage.setting.get(SettingBoxKey.tabBarSort),
    HomeTabType.values,
  );

  void setTabConfig() {
    tabs = _readTabs();

    tabController = TabController(
      initialIndex: max(0, tabs.indexOf(HomeTabType.rcmd)),
      length: tabs.length,
      vsync: this,
    );
  }

  void updateNavigation() {
    _configureTopBar();
    final next = _readTabs();
    if (const ListEquality<HomeTabType>().equals(next, tabs)) return;
    final active = tabs[tabController.index];
    tabController.dispose();
    tabs = next;
    tabController = TabController(
      length: next.length,
      vsync: this,
      initialIndex: max(0, next.indexOf(active)),
    );
  }

  @override
  void dispose() {
    _searchRevision.removeListener(_onSearchModeChanged);
    tabController.dispose();
    super.dispose();
  }

  void _onSearchModeChanged() {
    if (!enableSearchWord) return;
    defaultSearch.value = '';
    querySearchDefault();
  }

  Future<void> querySearchDefault() async {
    final revision = _searchRevision.value;
    try {
      final word = await SearchHttp.searchDefault();
      if (word != null && revision == _searchRevision.value) {
        defaultSearch.value = word;
      }
    } catch (_) {}
  }
}
