import 'package:PiliPlus/http/follow.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/member/tags.dart';
import 'package:PiliPlus/mx/design/mx_order_list.dart';
import 'package:PiliPlus/pages/follow/controller.dart';
import 'package:PiliPlus/utils/bili_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class FollowTagSortPage extends StatefulWidget {
  const FollowTagSortPage({super.key, required this.controller});

  final FollowController controller;

  @override
  State<FollowTagSortPage> createState() => _FollowTagSortPageState();
}

class _FollowTagSortPageState extends State<FollowTagSortPage> {
  final List<MemberTagItemModel> _defTags = <MemberTagItemModel>[];
  final List<MemberTagItemModel> _customTags = <MemberTagItemModel>[];

  @override
  void initState() {
    super.initState();
    for (final e in widget.controller.tabs) {
      if (BiliUtils.isCustomFollowTag(e.tagid)) {
        _customTags.add(e);
      } else {
        _defTags.add(e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fixedCount = _defTags.length;
    return MxOrderPage(
      title: '关注分组排序',
      onSave: _customTags.isNotEmpty ? _save : null,
      actionLabel: '完成',
      body: (padding) => MxOrderList(
        firstMovableIndex: fixedCount,
        padding: padding,
        header: _customTags.length > 1
            ? const MxOrderHint(detail: '默认分组固定在列表顶部')
            : const Padding(
                padding: EdgeInsets.fromLTRB(8, 4, 8, 12),
                child: Text('有两个或更多自定义分组时可以调整顺序'),
              ),
        itemCount: fixedCount + _customTags.length,
        onReorderItem: (oldIndex, newIndex) => setState(() {
          _customTags.insert(
            newIndex - fixedCount,
            _customTags.removeAt(oldIndex - fixedCount),
          );
        }),
        itemBuilder: (context, index) {
          final item = index < fixedCount
              ? _defTags[index]
              : _customTags[index - fixedCount];
          return ListTile(
            key: ValueKey(item.tagid),
            leading: const Icon(Icons.group_outlined),
            title: Text('${item.name} (${item.count})'),
            subtitle: item.tip?.isNotEmpty == true ? Text(item.tip!) : null,
          );
        },
      ),
    );
  }

  Future<void> _save() async {
    final res = await FollowHttp.sortFollowTag(
      tagids: _customTags.map((e) => e.tagid).join(','),
    );
    if (res.isSuccess) {
      SmartDialog.showToast('排序完成');
      final tabs = _defTags + _customTags;
      widget.controller
        ..tabs.value = tabs
        ..onInitTab()
        ..followState.value = Success(tabs.hashCode);
      if (mounted) Get.back();
    } else {
      res.toast();
    }
  }
}
