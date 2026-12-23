import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:PiliPlus/common/widgets/loading_widget/list_body.dart';
import 'package:PiliPlus/common/widgets/view_insets_safe_area.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/pages/common/multi_select/base.dart';
import 'package:PiliPlus/pages/common/search/common_search_controller.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

abstract class CommonSearchPageState<S extends StatefulWidget, R, T>
    extends State<S> {
  CommonSearchController<R, T> get controller;

  List<Widget>? get extraActions => null;

  List<Widget>? get multiSelectActions => null;

  @override
  Widget build(BuildContext context) {
    if (controller case final MultiSelectBase multiCtr) {
      return Obx(() {
        final enableMultiSelect = multiCtr.enableMultiSelect.value;
        return popScope(
          canPop: !enableMultiSelect,
          onPopInvokedWithResult: (didPop, result) {
            if (enableMultiSelect) {
              multiCtr.handleSelect();
            }
          },
          child: _build(enableMultiSelect ? multiCtr : null),
        );
      });
    }
    return _build(null);
  }

  Widget _build(MultiSelectBase? selection) {
    final style = TextButton.styleFrom(
      visualDensity: .compact,
      minimumSize: const Size(42, 36),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
    return MxProgressiveScaffold(
      titleSpacing: 6,
      leading: selection == null
          ? null
          : Center(
              child: MxCircleIsland(
                tooltip: '取消',
                onPressed: selection.handleSelect,
                icon: const Icon(Icons.close_outlined),
              ),
            ),
      actions: [
        MxToolbarActions(
          children: selection != null
              ? [
                  TextButton(
                    style: style,
                    onPressed: () => selection.handleSelect(checked: true),
                    child: const Text('全选'),
                  ),
                  ...?multiSelectActions,
                  TextButton(
                    style: style,
                    onPressed: () {
                      if (selection.checkedCount > 0) selection.onRemove();
                    },
                    child: Text(
                      '移除',
                      style: TextStyle(color: ColorScheme.of(context).error),
                    ),
                  ),
                ]
              : [
                  MxIslandAction(
                    tooltip: '搜索',
                    onPressed: () {
                      controller.focusNode.unfocus();
                      controller.onRefresh();
                    },
                    icon: const Icon(Icons.search_outlined, size: 22),
                  ),
                  ...?extraActions,
                ],
        ),
      ],
      title: selection != null
          ? Obx(() => Text('已选: ${selection.checkedCount}'))
          : MxIslandSurface(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 12),
                child: SizedBox(
                  height: 40,
                  child: TextField(
                    autofocus: true,
                    focusNode: controller.focusNode,
                    controller: controller.editController,
                    textInputAction: TextInputAction.search,
                    textAlignVertical: TextAlignVertical.center,
                    decoration: InputDecoration(
                      hintText: '搜索',
                      visualDensity: .standard,
                      border: InputBorder.none,
                      suffixIcon: IconButton(
                        tooltip: '清空',
                        icon: const Icon(Icons.clear, size: 22),
                        onPressed: () {
                          if (controller.onClear()) {
                            controller.focusNode.requestFocus();
                          }
                        },
                      ),
                    ),
                    onSubmitted: (value) {
                      controller.focusNode.unfocus();
                      controller.onRefresh();
                    },
                  ),
                ),
              ),
            ),
      body: ViewInsetsSafeArea(
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          controller: controller.scrollController,
          slivers: [
            const MxToolbarSpacer(),
            ViewSliverSafeArea(
              sliver: Obx(() => _buildBody(controller.loadingState.value)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(LoadingState<List<T>?> loadingState) {
    return SliverListBody(
      controller: controller,
      state: loadingState,
      loading: null,
      emptyIcon: controller.editController.text.isEmpty
          ? Icons.search
          : Icons.search_off,
      showEmptyRefresh: controller.editController.text.isNotEmpty,
      emptyMessage: controller.editController.text.isEmpty
          ? '输入关键词开始搜索'
          : '无搜索结果，试试其他关键词',
      builder: buildList,
    );
  }

  Widget buildList(List<T> list);
}
