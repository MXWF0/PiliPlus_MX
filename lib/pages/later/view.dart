import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/common/widgets/appbar/appbar.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/models/common/later_view_type.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_popover_menu.dart';
import 'package:PiliPlus/pages/later/base_controller.dart';
import 'package:PiliPlus/pages/later/controller.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/request_utils.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class LaterPage extends StatefulWidget {
  const LaterPage({super.key});

  @override
  State<LaterPage> createState() => _LaterPageState();
}

class _LaterPageState extends State<LaterPage>
    with SingleTickerProviderStateMixin {
  final LaterBaseController _baseCtr = Get.put(LaterBaseController());
  late final TabController _tabController;

  LaterController currCtr([int? index]) {
    final type = LaterViewType.values[index ?? _tabController.index];
    return Get.putOrFind(
      () => LaterController(type),
      tag: type.type.toString(),
    );
  }

  final _sortKey = GlobalKey();
  void listener() {
    (_sortKey.currentContext as Element?)?.markNeedsBuild();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: LaterViewType.values.length,
      vsync: this,
    )..addListener(listener);
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(listener)
      ..dispose();
    Get.delete<LaterBaseController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.viewPaddingOf(context);
    return Obx(
      () {
        final enableMultiSelect = _baseCtr.enableMultiSelect.value;
        final tabs = TabBar(
          // isScrollable: true,
          // tabAlignment: TabAlignment.start,
          controller: _tabController,
          tabs: LaterViewType.values.map((item) {
            final count = _baseCtr.counts[item.index];
            return Tab(
              text: '${item.title}${count != -1 ? '($count)' : ''}',
            );
          }).toList(),
          onTap: (_) {
            if (!_tabController.indexIsChanging) {
              currCtr().scrollController.animToTop();
            } else if (enableMultiSelect) {
              currCtr(_tabController.previousIndex).handleSelect();
            }
          },
        );
        return popScope(
          canPop: !enableMultiSelect,
          onPopInvokedWithResult: (didPop, result) {
            if (enableMultiSelect) {
              currCtr().handleSelect();
            }
          },
          child: SimpleScaffold(
            fab: Padding(
              padding: .only(
                right: kFloatingActionButtonMargin + padding.right,
                bottom: kFloatingActionButtonMargin + padding.bottom,
              ),
              child: Obx(
                () => currCtr().loadingState.value.isSuccess
                    ? AnimatedSlide(
                        offset: _baseCtr.isPlayAll.value
                            ? Offset.zero
                            : const Offset(0.75, 0),
                        duration: const Duration(milliseconds: 120),
                        child: GestureDetector(
                          onHorizontalDragDown: (details) =>
                              _baseCtr.dx = details.localPosition.dx,
                          onHorizontalDragStart: (details) =>
                              _baseCtr.setIsPlayAll(
                                details.localPosition.dx < _baseCtr.dx,
                              ),
                          child: MxCircleIsland(
                            size: 56,
                            haptic: false,
                            onPressed: () {
                              if (_baseCtr.isPlayAll.value) {
                                currCtr().toViewPlayAll();
                              } else {
                                _baseCtr.setIsPlayAll(true);
                              }
                            },
                            tooltip: '播放全部',
                            icon: const Icon(Icons.playlist_play),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            body: ViewSafeArea(
              child: ScrollUnderToolbar(
                extent: MxProgressiveScaffold.topInsetOf(
                  context,
                  bottomHeight: tabs.preferredSize.height,
                ),
                controller: _tabController,
                lockTabs: enableMultiSelect,
                toolbar: Column(
                  children: [_buildAppbar(enableMultiSelect), tabs],
                ),
                pages: LaterViewType.values.map((item) => item.page).toList(),
                underlaps: {
                  for (final type in LaterViewType.values) type.index,
                },
                leadingSpaces: const {},
                backdropGradient: MxProgressiveBlurBackdrop.toolbarGradient(
                  context,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppbar(bool enableMultiSelect) {
    final theme = Theme.of(context);
    Color color = theme.colorScheme.secondary;
    final btnStyle = TextButton.styleFrom(visualDensity: .compact);
    final textStyle = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    return MultiSelectAppBarWidget(
      visible: enableMultiSelect,
      ctr: currCtr(),
      actions: [
        TextButton(
          style: btnStyle,
          onPressed: () {
            final ctr = currCtr();
            RequestUtils.onCopyOrMove<LaterItemModel>(
              context: context,
              isCopy: true,
              ctr: ctr,
              mediaId: null,
              mid: ctr.mid,
            );
          },
          child: Text('复制', style: textStyle),
        ),
        TextButton(
          style: btnStyle,
          onPressed: () {
            final ctr = currCtr();
            RequestUtils.onCopyOrMove<LaterItemModel>(
              context: context,
              isCopy: false,
              ctr: ctr,
              mediaId: null,
              mid: ctr.mid,
            );
          },
          child: Text('移动', style: textStyle),
        ),
      ],
      child: AppBar(
        title: const Text('稍后再看'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: ModalRoute.of(context)?.impliesAppBarDismissal == true
            ? 60
            : null,
        leading: ModalRoute.of(context)?.impliesAppBarDismissal == true
            ? const Padding(
                padding: EdgeInsetsDirectional.only(start: 12),
                child: Center(child: MxBackIsland()),
              )
            : null,
        titleSpacing: ModalRoute.of(context)?.impliesAppBarDismissal == true
            ? null
            : 16,
        systemOverlayStyle: theme.brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        actions: [
          MxCapsuleIsland(
            children: [
              MxIslandAction(
                tooltip: '搜索',
                onPressed: () {
                  final mid = Accounts.main.mid;
                  Get.toNamed(
                    '/laterSearch',
                    arguments: {
                      'type': 0,
                      'mediaId': mid,
                      'mid': mid,
                      'title': '稍后再看',
                      'count': _baseCtr.counts[LaterViewType.all.index],
                    },
                  );
                },
                icon: const Icon(Icons.search),
              ),
              Builder(
                key: _sortKey,
                builder: (btnContext) {
                  final value = currCtr().asc.value;
                  return Tooltip(
                    message: '排序',
                    child: InkWell(
                      borderRadius: const BorderRadius.all(Radius.circular(16)),
                      onTap: () async {
                        final selected = await showMxPopoverMenu<bool>(
                          context: btnContext,
                          anchor: mxAnchorFromContext(btnContext),
                          selectedValue: value,
                          items: const [
                            MxMenuOption(value: false, label: '最近添加'),
                            MxMenuOption(value: true, label: '最早添加'),
                          ],
                        );
                        if (selected != null && selected != value) {
                          currCtr()
                            ..asc.value = selected
                            ..onReload();
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 2,
                          children: [
                            Text(
                              value ? '最早添加' : '最近添加',
                              style: TextStyle(fontSize: 13, color: color),
                            ),
                            Icon(
                              Icons.unfold_more_rounded,
                              size: 14,
                              color: color,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              Builder(
                builder: (btnContext) => Tooltip(
                  message: '清空',
                  child: InkWell(
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    onTap: () {
                      showMxPopoverMenu<int>(
                        context: btnContext,
                        anchor: mxAnchorFromContext(btnContext),
                        items: [
                          MxMenuOption(
                            value: 1,
                            label: '清空失效',
                            onTap: () => currCtr().toViewClear(context, 1),
                          ),
                          MxMenuOption(
                            value: 2,
                            label: '清空看完',
                            onTap: () => currCtr().toViewClear(context, 2),
                          ),
                          MxMenuOption(
                            value: 0,
                            label: '清空全部',
                            destructive: true,
                            onTap: () => currCtr().toViewClear(context),
                          ),
                        ],
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          Text(
                            '清空',
                            style: TextStyle(fontSize: 13, color: color),
                          ),
                          Icon(
                            Icons.unfold_more_rounded,
                            size: 14,
                            color: color,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
        ],
      ),
    );
  }
}
