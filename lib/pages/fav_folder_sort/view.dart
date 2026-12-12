import 'package:PiliPlus/http/fav.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/fav/fav_folder/list.dart';
import 'package:PiliPlus/mx/design/mx_order_list.dart';
import 'package:PiliPlus/pages/fav/video/controller.dart';
import 'package:PiliPlus/pages/fav/video/widgets/item.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class FavFolderSortPage extends StatefulWidget {
  const FavFolderSortPage({super.key, required this.favController});

  final FavController favController;

  @override
  State<FavFolderSortPage> createState() => _FavFolderSortPageState();
}

class _FavFolderSortPageState extends State<FavFolderSortPage> {
  FavController get _favController => widget.favController;
  bool _saving = false;
  bool _dragging = false;

  late List<FavFolderInfo> sortList = List<FavFolderInfo>.from(
    _favController.loadingState.value.data!,
  );

  @override
  Widget build(BuildContext context) {
    return MxOrderPage(
      title: '收藏夹排序',
      onSave: _saving || _dragging ? null : _save,
      actionLabel: _saving ? '保存中…' : '完成',
      body: _buildBody,
    );
  }

  Future<void> _save() async {
    if (_saving || _dragging) return;
    setState(() => _saving = true);
    final order = List<FavFolderInfo>.of(sortList);
    try {
      final result = await FavHttp.sortFavFolder(
        sort: order.map((item) => item.id).join(','),
      );
      if (result.isSuccess) {
        if (!_favController.isClosed) {
          _favController.loadingState.value = Success(order);
        }
        SmartDialog.showToast('排序完成');
        if (mounted && ModalRoute.of(context)?.isCurrent == true) Get.back();
      } else {
        result.toast();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void onReorderItem(int oldIndex, int newIndex) {
    sortList.insert(newIndex, sortList.removeAt(oldIndex));

    setState(() {});
  }

  Widget _buildBody(EdgeInsets padding) {
    return MxOrderList(
      firstMovableIndex: 1,
      reorderEnabled: !_saving,
      onReorderStart: (_) => setState(() => _dragging = true),
      onReorderEnd: (_) => setState(() => _dragging = false),
      onReorderItem: onReorderItem,
      itemCount: sortList.length,
      padding: padding,
      header: const MxOrderHint(detail: '默认收藏夹始终位于首位'),
      itemBuilder: (context, index) {
        final item = sortList[index];
        return SizedBox(
          key: ValueKey(item.id),
          height: 110,
          child: FavVideoItem(
            heroTag: item.id.toString(),
            item: item,
          ),
        );
      },
    );
  }
}
