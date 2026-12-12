import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/models/common/enum_with_label.dart';
import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/mx_order_list.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class BarSetPage extends StatefulWidget {
  const BarSetPage({super.key});

  @override
  State<BarSetPage> createState() => _BarSetPageState();
}

class _BarSetPageState extends State<BarSetPage> {
  late final String key;
  late final String title;
  late final List<Pair<EnumWithLabel, bool>> list;
  late final bool requireAll;

  @override
  void initState() {
    super.initState();
    final Map<String, dynamic> args = Get.arguments;
    key = args['key'];
    title = args['title'];
    requireAll = args['requireAll'] == true;
    final bars = args['defaultBars'] as List<EnumWithLabel>;
    final stored = GStorage.setting.get(key);
    final cache =
        stored is List &&
            (!requireAll || bars.every((bar) => stored.contains(bar.index)))
        ? stored
        : null;
    list = bars
        .map((e) => Pair(first: e, second: cache?.contains(e.index) ?? true))
        .toList();
    if (cache != null && cache.isNotEmpty) {
      final cacheIndex = {for (int i = 0; i < cache.length; i++) cache[i]: i};
      list.sort((a, b) {
        final indexA = cacheIndex[a.first.index] ?? cacheIndex.length;
        final indexB = cacheIndex[b.first.index] ?? cacheIndex.length;
        return indexA.compareTo(indexB);
      });
    }
  }

  Future<void> saveEdit() async {
    if (!list.any((entry) => entry.second)) {
      SmartDialog.showToast('至少保留一个标签页');
      return;
    }
    await GStorage.putSetting(
      key,
      list.where((e) => e.second).map((e) => e.first.index).toList(),
    );
    SmartDialog.showToast('已保存');
  }

  Future<void> onReset() async {
    await GStorage.setting.delete(key);
    MxConfigBus.instance.notifyKey(key);
    if (mounted) Get.back();
    SmartDialog.showToast('已重置');
  }

  void onReorderItem(int oldIndex, int newIndex) {
    list.insert(newIndex, list.removeAt(oldIndex));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MxOrderPage(
      title: title,
      actionLabel: '保存',
      onSave: saveEdit,
      onReset: onReset,
      body: (padding) => MxOrderList(
        padding: padding,
        itemCount: list.length,
        onReorderItem: onReorderItem,
        header: MxOrderHint(
          detail: requireAll ? '按底部导航栏从左到右排列' : '勾选要显示的首页标签，至少保留一项',
        ),
        itemBuilder: (context, index) {
          final entry = list[index];
          final bar = entry.first;
          final leading = switch (bar) {
            NavigationBarType(:final icon) => icon,
            HomeTabType.live => const Icon(Icons.live_tv_outlined),
            HomeTabType.rcmd => const Icon(Icons.recommend_outlined),
            HomeTabType.hot => const Icon(Icons.local_fire_department_outlined),
            HomeTabType.rank => const Icon(Icons.grid_view_outlined),
            HomeTabType.bangumi => const Icon(Icons.animation_outlined),
            HomeTabType.cinema => const Icon(Icons.movie_outlined),
            _ => null,
          };
          const insets = EdgeInsetsDirectional.only(start: 16);
          return requireAll
              ? ListTile(
                  key: ValueKey(bar),
                  contentPadding: insets,
                  leading: leading,
                  title: Text(bar.label),
                )
              : CheckboxListTile(
                  key: ValueKey(bar),
                  contentPadding: insets,
                  controlAffinity: ListTileControlAffinity.trailing,
                  value: entry.second,
                  onChanged: (value) => setState(() => entry.second = value!),
                  title: Text(bar.label),
                  secondary: leading,
                );
        },
      ),
    );
  }
}
