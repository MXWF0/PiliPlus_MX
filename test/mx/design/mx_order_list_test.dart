import 'dart:io';

import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/mx/design/mx_order_list.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/pages/setting/pages/bar_set.dart';
import 'package:PiliPlus/pages/setting/widgets/ordered_multi_select_dialog.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

Finder handle(String rowTitle) => find.descendant(
  of: find
      .ancestor(of: find.text(rowTitle), matching: find.byType(WeekoCard))
      .first,
  matching: find.byIcon(Icons.drag_indicator_rounded),
);

Future<void> moveWithMenu(
  WidgetTester tester,
  String row,
  String action,
) async {
  await tester.tap(handle(row));
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
}

void main() {
  late Directory temp;

  setUpAll(() async {
    temp = await Directory.systemTemp.createTemp('pili-order-list-');
    Hive.init(temp.path);
    GStorage.setting = await Hive.openBox('setting');
  });

  tearDownAll(() async {
    await Hive.close();
    await temp.delete(recursive: true);
  });

  testWidgets('a fixed row stays first when dragging or using the move menu', (
    tester,
  ) async {
    final items = ['固定', '甲', '乙', '丙'];
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => MxOrderPage(
            title: '测试顺序',
            actionLabel: '保存',
            onSave: () {},
            body: (padding) => MxOrderList(
              itemCount: items.length,
              firstMovableIndex: 1,
              padding: padding,
              onReorderItem: (oldIndex, newIndex) => setState(() {
                items.insert(newIndex, items.removeAt(oldIndex));
              }),
              itemBuilder: (context, index) => ListTile(
                key: ValueKey(items[index]),
                title: Text(items[index]),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byTooltip('固定位置'), findsOneWidget);
    await moveWithMenu(tester, '丙', '上移');
    expect(items, ['固定', '甲', '丙', '乙']);

    final drag = await tester.startGesture(tester.getCenter(handle('乙')));
    await tester.pump(const Duration(milliseconds: 600));
    await drag.moveBy(const Offset(0, -100));
    await tester.pumpAndSettle();
    await drag.up();
    await tester.pumpAndSettle();
    expect(items, ['固定', '乙', '甲', '丙']);

    tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .onReorderItem!(3, 0);
    expect(items, ['固定', '乙', '甲', '丙']);
  });

  testWidgets('priority dialog saves reordered selections with large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 550));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    List<String>? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.4),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Material(
            child: TextButton(
              onPressed: () async {
                result = await showDialog<List<String>>(
                  context: context,
                  builder: (context) => const OrderedMultiSelectDialog(
                    title: Text('优先级设置'),
                    initValues: ['second', 'first'],
                    values: {
                      'first': '选项一',
                      'second': '选项二',
                      'third': '选项三',
                    },
                  ),
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('选项二')).dy,
      lessThan(tester.getTopLeft(find.text('选项一')).dy),
    );
    await moveWithMenu(tester, '选项一', '上移');
    await tester.ensureVisible(find.text('选项三'));
    await tester.tap(find.text('选项三'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(result, ['first', 'second', 'third']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home visibility and navigation keep their separate save rules', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        builder: FlutterSmartDialog.init(),
        navigatorObservers: [FlutterSmartDialog.observer],
        getPages: [
          GetPage(name: '/barSetting', page: () => const BarSetPage()),
        ],
        home: const Material(child: Text('设置入口')),
      ),
    );
    Get.toNamed<void>(
      '/barSetting',
      arguments: {
        'key': SettingBoxKey.tabBarSort,
        'title': '首页标签页',
        'defaultBars': HomeTabType.values,
      },
    );
    await tester.pumpAndSettle();
    final checks = find.byType(CheckboxListTile);
    expect(checks, findsNWidgets(6));
    for (final label in HomeTabType.values.map((tab) => tab.label)) {
      await tester.tap(find.text(label));
    }
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(GStorage.setting.get(SettingBoxKey.tabBarSort), isNull);
    await tester.tap(find.text('推荐'));
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(checks.at(1)).value, isTrue);
    await tester.runAsync(() async {
      await tester.tap(find.text('保存'));
      await GStorage.setting.flush();
    });
    await tester.pumpAndSettle();
    expect(GStorage.setting.get(SettingBoxKey.tabBarSort), [
      HomeTabType.rcmd.index,
    ]);
    await tester.pageBack();
    await tester.pumpAndSettle();

    Get.toNamed<void>(
      '/barSetting',
      arguments: {
        'key': SettingBoxKey.navBarSort,
        'title': '导航栏顺序',
        'defaultBars': NavigationBarType.defaultOrder,
        'requireAll': true,
      },
    );
    await tester.pumpAndSettle();
    expect(checks, findsNothing);
    await moveWithMenu(tester, '会员购', '上移');
    await tester.runAsync(() async {
      await tester.tap(find.text('保存'));
      await GStorage.setting.flush();
    });
    await tester.pumpAndSettle();
    expect(GStorage.setting.get(SettingBoxKey.navBarSort), [
      NavigationBarType.home.index,
      NavigationBarType.mall.index,
      NavigationBarType.dynamics.index,
      NavigationBarType.mine.index,
    ]);
    await tester.pump(const Duration(seconds: 3));
  });
}
