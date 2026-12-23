import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/models/common/search/search_type.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/pages/search/controller.dart';
import 'package:PiliPlus/pages/search_panel/all/view.dart';
import 'package:PiliPlus/pages/search_panel/article/view.dart';
import 'package:PiliPlus/pages/search_panel/live/view.dart';
import 'package:PiliPlus/pages/search_panel/pgc/view.dart';
import 'package:PiliPlus/pages/search_panel/user/view.dart';
import 'package:PiliPlus/pages/search_panel/video/view.dart';
import 'package:PiliPlus/pages/search_result/controller.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class SearchResultPage extends StatefulWidget {
  const SearchResultPage({super.key});

  @override
  State<SearchResultPage> createState() => _SearchResultPageState();
}

class _SearchResultPageState extends State<SearchResultPage>
    with SingleTickerProviderStateMixin {
  late SearchResultController _searchResultController;
  late TabController _tabController;
  final String _tag = DateTime.now().millisecondsSinceEpoch.toString();
  final bool _isFromSearch = Get.arguments?['fromSearch'] ?? false;
  SSearchController? sSearchController;

  @override
  void initState() {
    super.initState();
    _searchResultController = Get.put(
      SearchResultController(),
      tag: _tag,
    );

    _tabController = TabController(
      vsync: this,
      initialIndex: Get.arguments?['initIndex'] ?? 0,
      length: SearchType.actives.length,
    );

    if (_isFromSearch) {
      try {
        sSearchController = Get.find<SSearchController>(
          tag: Get.parameters['tag'],
        );
        _tabController.addListener(listener);
      } catch (_) {}
    }
  }

  void listener() {
    sSearchController?.initIndex = _tabController.index;
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(listener)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal == true;
    final appBar = AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      leadingWidth: canPop ? 60 : null,
      leading: canPop
          ? const Padding(
              padding: EdgeInsetsDirectional.only(start: 12),
              child: Center(child: MxBackIsland()),
            )
          : null,
      titleSpacing: canPop ? 4 : 14,
      systemOverlayStyle:
          theme.appBarTheme.systemOverlayStyle ??
          (theme.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark),
      title: GestureDetector(
        onTap: () {
          if (_isFromSearch) {
            Get.back(result: true);
          } else {
            Get.offNamed(
              '/search',
              parameters: {'text': _searchResultController.keyword},
            );
          }
        },
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 14),
          child: MxPressMotion(
            depth: .035,
            child: MxIslandSurface(
              child: SizedBox(
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_outlined,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _searchResultController.keyword,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    const tabPadding = EdgeInsets.only(top: 4, left: 8, right: 8);
    final tabs = TabBar(
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      padding: tabPadding,
      controller: _tabController,
      tabs: SearchType.actives
          .map(
            (item) => Obx(
              () {
                int count = _searchResultController.count[item.index];
                return Tab(
                  text:
                      '${item.label}${count != -1 ? ' ${count > 99 ? '99+' : count}' : ''}',
                );
              },
            ),
          )
          .toList(),
      isScrollable: true,
      indicatorWeight: 0,
      indicatorPadding: const EdgeInsets.symmetric(
        horizontal: 3,
        vertical: 8,
      ),
      indicator: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      labelColor: theme.colorScheme.onSecondaryContainer,
      labelStyle:
          TabBarTheme.of(
            context,
          ).labelStyle?.copyWith(fontSize: 13) ??
          const TextStyle(fontSize: 13),
      dividerColor: Colors.transparent,
      dividerHeight: 0,
      unselectedLabelColor: colors.onSurface,
      tabAlignment: TabAlignment.start,
      onTap: (index) {
        if (!_tabController.indexIsChanging) {
          if (_searchResultController.toTopIndex.value == index) {
            _searchResultController.toTopIndex.refresh();
          } else {
            _searchResultController.toTopIndex.value = index;
          }
        }
      },
    );
    final pages = SearchType.actives
        .map(
          (item) => switch (item) {
            .all => SearchAllPanel(
              tag: _tag,
              searchType: item,
              keyword: _searchResultController.keyword,
            ),
            .video => SearchVideoPanel(
              tag: _tag,
              searchType: item,
              keyword: _searchResultController.keyword,
            ),
            .media_bangumi || .media_ft => SearchPgcPanel(
              tag: _tag,
              searchType: item,
              keyword: _searchResultController.keyword,
            ),
            .live_room => SearchLivePanel(
              tag: _tag,
              searchType: item,
              keyword: _searchResultController.keyword,
            ),
            .bili_user => SearchUserPanel(
              tag: _tag,
              searchType: item,
              keyword: _searchResultController.keyword,
            ),
            .article => SearchArticlePanel(
              tag: _tag,
              searchType: item,
              keyword: _searchResultController.keyword,
            ),
          },
        )
        .toList();
    return SimpleScaffold(
      body: ScrollUnderToolbar(
        readableBackdrop: true,
        extent:
            AppBar.preferredHeightFor(context, appBar.preferredSize) +
            MediaQuery.paddingOf(context).top +
            tabs.preferredSize.height +
            tabPadding.top,
        controller: _tabController,
        pages: pages.map((page) => ViewSafeArea(child: page)).toList(),
        underlaps: {for (var index = 0; index < pages.length; index++) index},
        leadingSpaces: const {},
        toolbar: Column(
          children: [
            appBar,
            ViewSafeArea(child: tabs),
          ],
        ),
      ),
    );
  }
}
