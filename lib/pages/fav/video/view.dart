import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/loading_widget/list_body.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/fav/fav_folder/list.dart';
import 'package:PiliPlus/pages/fav/video/controller.dart';
import 'package:PiliPlus/pages/fav/video/widgets/item.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class FavVideoPage extends StatefulWidget {
  const FavVideoPage({super.key});

  @override
  State<FavVideoPage> createState() => _FavVideoPageState();
}

class _FavVideoPageState extends State<FavVideoPage>
    with AutomaticKeepAliveClientMixin, GridMixin {
  final FavController _favController = Get.find<FavController>();

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return refreshIndicator(
      onRefresh: _favController.onRefresh,
      child: CustomScrollView(
        controller: _favController.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(
              top: (ToolbarScrollInset.of(context)?.extent ?? 0) + 7,
              bottom: 100 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            sliver: Obx(
              () => _buildBody(_favController.loadingState.value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(LoadingState<List<FavFolderInfo>?> loadingState) {
    return SliverListBody(
      controller: _favController,
      state: loadingState,
      loading: gridSkeleton,
      emptyMessage: '还没有收藏夹',
      builder: (response) => SliverGrid.builder(
        gridDelegate: gridDelegate,
        itemBuilder: (BuildContext context, int index) {
          if (index == response.length - 1) {
            _favController.onLoadMore();
          }
          final item = response[index];
          return FavVideoItem(
            key: ValueKey(item.id),
            item: item,
            onFolderClosed: (res) {
              if (res) {
                _favController.loadingState
                  ..value.data!.removeWhere((folder) => folder.id == item.id)
                  ..refresh();
              }
            },
          );
        },
        itemCount: response.length,
      ),
    );
  }
}
