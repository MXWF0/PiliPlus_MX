import 'dart:typed_data';

import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/common/widgets/dialog/report.dart';
import 'package:PiliPlus/common/widgets/dialog/report_member.dart';
import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/common/widgets/video_popup_menu.dart';
import 'package:PiliPlus/models/common/account_type.dart';
import 'package:PiliPlus/models/home/rcmd/result.dart';
import 'package:PiliPlus/models/model_video.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/mx_popover_menu.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/pages/search/widgets/search_text.dart';
import 'package:PiliPlus/pages/setting/widgets/slider_dialog.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/menu_row.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/global_data.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

class _SimpleVideo extends BaseSimpleVideoItemModel {}

class _UnknownOwner extends BaseOwner {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
    GStorage.localCache = await Hive.openBox('localCache', bytes: Uint8List(0));
  });

  tearDownAll(() async {
    await Hive.close();
  });

  testWidgets('showConfirmDialog renders WeekoDialog with flat 48dp actions', (
    tester,
  ) async {
    bool? result;
    const scheme = ColorScheme.dark();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.from(colorScheme: scheme),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showConfirmDialog(
                  context: context,
                  title: const Text('删除确认'),
                  content: const Text('将永久移除此项'),
                  confirmLabel: '删除',
                  destructive: true,
                );
              },
              child: const Text('触发'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('触发'));
    await tester.pumpAndSettle();
    expect(find.byType(WeekoDialog), findsOneWidget);
    final cancel = find.widgetWithText(TextButton, '取消');
    final confirm = find.widgetWithText(TextButton, '删除');
    expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(confirm).height, greaterThanOrEqualTo(48));
    expect(
      tester.widget<TextButton>(confirm).style!.foregroundColor!.resolve({}),
      scheme.error,
    );

    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(result, isTrue);

    await tester.tap(find.text('触发'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('DialogOption keeps 48dp minimum touch height', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SimpleDialog(
            children: [
              DialogOption(child: Text('选项一')),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(DialogOption)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('WeekoSheetSurface adapts handle and G2 shape by orientation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget buildSheet() => const MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 400,
          child: WeekoSheetSurface(child: Center(child: Text('内容'))),
        ),
      ),
    );

    tester.view.physicalSize = const Size(375, 800);
    await tester.pumpWidget(buildSheet());
    expect(find.byType(WeekoSheetHandle), findsOneWidget);
    var material = tester.widget<Material>(
      find.descendant(
        of: find.byType(WeekoSheetSurface),
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.shape is G2ShapeBorder,
        ),
      ),
    );
    var shape = material.shape! as G2ShapeBorder;
    expect(shape.radius, WeekoStyle.sheetRadius);
    expect(shape.topOnly, isTrue);

    tester.view.physicalSize = const Size(800, 375);
    await tester.pumpWidget(buildSheet());
    expect(find.byType(WeekoSheetHandle), findsNothing);
    material = tester.widget<Material>(
      find.descendant(
        of: find.byType(WeekoSheetSurface),
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.shape is G2ShapeBorder,
        ),
      ),
    );
    shape = material.shape! as G2ShapeBorder;
    expect(shape.radius, WeekoStyle.dialogRadius);
    expect(shape.topOnly, isFalse);
  });

  testWidgets(
    'showWeekoActionSheet renders grouped cards and destructive row',
    (
      tester,
    ) async {
      var deleted = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showWeekoActionSheet(
                  context,
                  title: '操作菜单',
                  groups: [
                    WeekoActionGroup(
                      title: '常规',
                      items: [
                        WeekoActionItem(
                          title: '分享',
                          leading: const Icon(Icons.share_outlined),
                          onTap: () {},
                        ),
                      ],
                    ),
                    WeekoActionGroup(
                      items: [
                        WeekoActionItem(
                          title: '删除',
                          destructive: true,
                          onTap: () => deleted = true,
                        ),
                      ],
                    ),
                  ],
                ),
                child: const Text('打开菜单'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开菜单'));
      await tester.pumpAndSettle();
      expect(find.text('操作菜单'), findsOneWidget);
      expect(find.byType(WeekoSection), findsOneWidget);
      expect(find.byType(WeekoCard), findsNWidgets(2));
      expect(
        tester.getSize(find.widgetWithText(ListTile, '删除')).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(deleted, isTrue);
    },
  );

  testWidgets('chips use flat G2 control shape without borders', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ActionRowLineItem(selectStatus: false, text: '标签'),
              SearchText(text: '筛选'),
            ],
          ),
        ),
      ),
    );
    for (final ancestor in [
      find.byType(ActionRowLineItem),
      find.byType(SearchText),
    ]) {
      final mat = tester.widget<Material>(
        find.descendant(of: ancestor, matching: find.byType(Material)),
      );
      final shape = mat.shape! as G2ShapeBorder;
      expect(shape.radius, WeekoStyle.controlRadius);
      expect(shape.side, BorderSide.none);
    }
  });

  testWidgets(
    'WeekoSheetHeader and WeekoSliderTile support tap, value, and reset',
    (
      tester,
    ) async {
      var tappedInfo = false;
      var sliderValue = 1.5;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  WeekoSheetHeader(
                    title: '参数设置',
                    infoIcon: true,
                    onTitleTap: () => tappedInfo = true,
                    trailing: const Text('提示'),
                  ),
                  WeekoSliderTile(
                    label: '缩放比例',
                    valueText: '${sliderValue.toStringAsFixed(1)}x',
                    value: sliderValue,
                    min: 0.5,
                    max: 2.5,
                    divisions: 20,
                    resetTooltip: '重置',
                    onChanged: (val) => setState(() => sliderValue = val),
                    onReset: () => setState(() => sliderValue = 1.0),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('参数设置'));
      expect(tappedInfo, isTrue);
      expect(find.text('提示'), findsOneWidget);
      expect(find.text('1.5x'), findsOneWidget);

      await tester.tap(find.byTooltip('重置'));
      await tester.pump();
      expect(sliderValue, 1.0);
      expect(find.text('1.0x'), findsOneWidget);
    },
  );

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets(
      'weekoDarkPopupItem highlights selected option on $brightness',
      (
        tester,
      ) async {
        final scheme = ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: brightness,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.from(colorScheme: scheme),
            home: Scaffold(
              body: Builder(
                builder: (context) => PopupMenuButton<String>(
                  color: WeekoStyle.darkOverlayColor,
                  shape: WeekoStyle.darkOverlayShape,
                  itemBuilder: (context) => [
                    weekoDarkPopupItem<String>(
                      context,
                      value: 'a',
                      label: '1.0X',
                      selected: true,
                    ),
                    weekoDarkPopupItem<String>(
                      context,
                      value: 'b',
                      label: '1.5X',
                    ),
                    weekoDarkPopupItem<String>(
                      context,
                      value: 'c',
                      label: '2.0X',
                      enabled: false,
                    ),
                  ],
                  child: const Text('弹出菜单'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('弹出菜单'));
        await tester.pumpAndSettle();

        final expectedAccent = brightness == Brightness.dark
            ? scheme.primary
            : scheme.inversePrimary;
        expect(
          tester.widget<Text>(find.text('1.0X')).style!.color,
          expectedAccent,
        );
        expect(
          tester.widget<Text>(find.text('1.5X')).style!.color,
          Colors.white,
        );
        expect(
          tester.widget<Text>(find.text('2.0X')).style!.color,
          const Color(0x62FFFFFF),
        );
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'WeekoSliderTile supports manual numeric input with scale, offset, and bounds',
    (tester) async {
      var opacity = 0.4;
      var opacityEnd = -1.0;
      var fontWeight = 5.0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  WeekoSliderTile(
                    label: '不透明度',
                    valueText: '${(opacity * 100).round()}%',
                    value: opacity,
                    min: 0,
                    max: 1,
                    divisions: 100,
                    inputScale: 100,
                    inputDecimals: 0,
                    inputSuffix: '%',
                    onChanged: (val) => setState(() => opacity = val),
                    onChangeEnd: (val) => opacityEnd = val,
                  ),
                  WeekoSliderTile(
                    label: '字体粗细',
                    valueText: '${fontWeight.round() + 1}',
                    value: fontWeight,
                    min: 0,
                    max: 8,
                    divisions: 8,
                    inputOffset: 1,
                    inputDecimals: 0,
                    onChanged: (val) => setState(() => fontWeight = val),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('40%'), findsOneWidget);
      await tester.tap(find.text('40%'));
      await tester.pumpAndSettle();

      expect(find.text('范围：0 ~ 100%'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '120');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(find.text('请输入 0 ~ 100 之间的数值'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '75');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(opacity, closeTo(0.75, 1e-6));
      expect(opacityEnd, closeTo(0.75, 1e-6));
      expect(find.text('75%'), findsOneWidget);

      await tester.tap(find.text('6'));
      await tester.pumpAndSettle();
      expect(find.text('范围：1 ~ 9'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '8');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(fontWeight, closeTo(7, 1e-6));
      expect(find.text('8'), findsOneWidget);
    },
  );

  testWidgets(
    'SliderDialog synchronizes manual numeric input and blocks out-of-range submit',
    (tester) async {
      double? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showDialog<double>(
                    context: context,
                    builder: (_) => const SliderDialog(
                      title: Text('播放器音量'),
                      value: 100,
                      min: 100,
                      max: 300,
                      divisions: 40,
                      precise: 0,
                      suffix: '%',
                    ),
                  );
                },
                child: const Text('打开音量'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开音量'));
      await tester.pumpAndSettle();
      expect(find.text('范围：100 ~ 300%'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '225');
      await tester.pump();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 225);

      await tester.enterText(find.byType(TextField), '350');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(find.text('请输入 100 ~ 300 之间的数值'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '180');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(result, 180);
    },
  );

  testWidgets(
    'autoWrapReportDialog renders WeekoDialog, validates required text, and supports local block',
    (tester) async {
      var removed = false;
      var reported = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => autoWrapReportDialog(
                  context,
                  mid: () => 987654,
                  onRemove: () => removed = true,
                  ReportOptions.dynamicReport,
                  (reasonType, reasonDesc, banUid) {
                    reported = true;
                    throw UnimplementedError();
                  },
                ),
                child: const Text('打开举报'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开举报'));
      await tester.pumpAndSettle();
      expect(find.byType(WeekoDialog), findsOneWidget);
      expect(find.text('提交举报'), findsOneWidget);

      await tester.tap(find.text('其他*'));
      await tester.pumpAndSettle();
      expect(find.text('补充说明（必填）'), findsOneWidget);

      await tester.tap(find.text('提交举报'));
      await tester.pumpAndSettle();
      expect(find.text('理由不能为空'), findsOneWidget);
      expect(reported, isFalse);

      await tester.tap(find.text('仅本地屏蔽该用户'));
      await tester.pumpAndSettle();
      expect(find.byType(WeekoDialog), findsNothing);
      expect(removed, isTrue);
      expect(GlobalData().blackMids.contains(987654), isTrue);
    },
  );

  testWidgets(
    'showMemberReportDialog renders WeekoDialog with selectable reasons and WeekoActionRow',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showMemberReportDialog(
                  context,
                  name: '测试用户',
                  mid: 123456,
                ),
                child: const Text('打开成员举报'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开成员举报'));
      await tester.pumpAndSettle();
      expect(find.byType(WeekoDialog), findsOneWidget);
      expect(find.text('举报: 测试用户'), findsOneWidget);
      expect(find.text('uid: 123456'), findsOneWidget);
      expect(find.text('提交举报'), findsOneWidget);

      await tester.tap(find.text('头像违规'));
      await tester.pump();
      expect(find.byIcon(Icons.check_box), findsOneWidget);

      await tester.tap(find.text('不实信息'));
      await tester.pump();
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.byType(WeekoDialog), findsNothing);
    },
  );

  testWidgets(
    'VideoPopupMenu hides BV and incognito, renames profile action, and uses 38dp compact rows',
    (tester) async {
      final item = RcmdVideoItemAppModel.fromJson({
        'param': '12345',
        'bvid': 'BV1xx411c7mD',
        'title': '测试推荐视频',
        'card_goto': 'av',
        'args': {'up_name': '测试UP主', 'up_id': 88888},
        'player_args': {'aid': 12345, 'cid': 67890, 'duration': 120},
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: VideoPopupMenu(
                iconSize: 17,
                videoItem: item,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.more_vert_outlined));
      await tester.pumpAndSettle();

      expect(find.textContaining('BV'), findsNothing);
      expect(find.textContaining('无痕模式'), findsNothing);
      expect(find.text('访问主页'), findsOneWidget);
      expect(find.text('访问：测试UP主'), findsNothing);
      expect(find.text('不感兴趣'), findsOneWidget);
      expect(find.text('拉黑：测试UP主'), findsOneWidget);

      final items = tester.widgetList<MxPopoverMenuItem>(
        find.byType(MxPopoverMenuItem),
      );
      expect(items, isNotEmpty);
      for (final menuItem in items) {
        expect(menuItem.height, 38);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('home video menu follows saved visibility without a reload', (
    tester,
  ) async {
    final mainIndex = AccountType.main.index;
    final previousAccount = Accounts.main;
    Accounts.accountMode[mainIndex] = LoginAccount(
      BiliCookieJar.fromJson({'DedeUserID': '123', 'bili_jct': 'csrf'}),
      'access-key',
      null,
      null,
      'fixture-buvid',
    );
    addTearDown(() => Accounts.accountMode[mainIndex] = previousAccount);
    final item = RcmdVideoItemAppModel.fromJson({
      'param': '12345',
      'bvid': 'BV1xx411c7mD',
      'title': '测试推荐视频',
      'card_goto': 'av',
      'args': {'up_name': '测试UP主', 'up_id': 88888},
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => MxConfigScope(child: child!),
        home: Scaffold(
          body: Center(
            child: VideoPopupMenu(
              iconSize: 17,
              videoItem: item,
              isHomeFeed: true,
            ),
          ),
        ),
      ),
    );

    final button = find.byIcon(Icons.more_vert_outlined);
    await GStorage.putSetting(SettingBoxKey.legacyHomeVideoMenuActions, [
      'watchLater',
      'favorite',
      'aiSummary',
      'dislike',
      'block',
      'copyLink',
    ]);
    addTearDown(
      () => GStorage.setting.delete(SettingBoxKey.legacyHomeVideoMenuActions),
    );
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('分享'), findsOneWidget);
    expect(find.text('缓存'), findsOneWidget);
    expect(find.text('复制链接'), findsOneWidget);
    expect(find.text('加入稍后再看'), findsOneWidget);
    expect(find.text('加入收藏'), findsOneWidget);
    expect(find.text('访问主页'), findsNothing);
    expect(find.text('不感兴趣'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await GStorage.putSetting(SettingBoxKey.homeVideoMenuActions, [
      'download',
      'favorite',
      'share',
    ]);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    final favorite = tester.getCenter(find.text('加入收藏')).dy;
    expect(tester.getCenter(find.text('缓存')).dy, lessThan(favorite));
    expect(tester.getCenter(find.text('分享')).dy, greaterThan(favorite));
    expect(find.text('复制链接'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await GStorage.putSetting(SettingBoxKey.homeVideoMenuActions, ['copyLink']);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('复制链接'), findsOneWidget);
    expect(find.text('加入稍后再看'), findsNothing);
    expect(find.text('加入收藏'), findsNothing);
    expect(find.text('分享'), findsNothing);
    expect(find.text('缓存'), findsNothing);
    expect(find.text('不感兴趣'), findsNothing);
    expect(find.text('拉黑：测试UP主'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await GStorage.putSetting(SettingBoxKey.homeVideoMenuActions, <String>[]);
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    await GStorage.putSetting(SettingBoxKey.homeVideoMenuActions, null);
  });

  testWidgets('video menu guards missing owner and malformed favorite id', (
    tester,
  ) async {
    final previous = Accounts.main;
    Accounts.accountMode[AccountType.main.index] = LoginAccount(
      BiliCookieJar.fromJson({'DedeUserID': '123', 'bili_jct': 'csrf'}),
      'access-key',
      null,
      null,
      'fixture-buvid',
    );
    addTearDown(() => Accounts.accountMode[AccountType.main.index] = previous);
    final item = _SimpleVideo()
      ..bvid = 'bad-bvid'
      ..owner = _UnknownOwner();
    await tester.pumpWidget(
      MaterialApp(
        builder: FlutterSmartDialog.init(),
        navigatorObservers: [FlutterSmartDialog.observer],
        home: Scaffold(
          body: VideoPopupMenu(iconSize: 17, videoItem: item, isHomeFeed: true),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.more_vert_outlined));
    await tester.pumpAndSettle();
    expect(find.textContaining('拉黑'), findsNothing);
    expect(find.text('复制链接'), findsOneWidget);
    await tester.tap(find.text('加入收藏'));
    await tester.pumpAndSettle();
    expect(find.text('无法识别视频'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('video block menu uses a readable label for an unnamed owner', (
    tester,
  ) async {
    final item = _SimpleVideo()..owner = (_UnknownOwner()..mid = 456);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VideoPopupMenu(iconSize: 17, videoItem: item, isHomeFeed: true),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.more_vert_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('拉黑：该 UP 主'));
    await tester.pumpAndSettle();
    expect(find.textContaining('确定拉黑 该 UP 主（456）？'), findsOneWidget);
    expect(find.textContaining('null'), findsNothing);
  });

  testWidgets(
    'manual slider input drops a result after the slider is removed',
    (tester) async {
      final show = ValueNotifier(true);
      addTearDown(show.dispose);
      int changes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: show,
              builder: (_, visible, _) => visible
                  ? WeekoSliderTile(
                      label: '手动输入测试',
                      valueText: '20',
                      value: 20,
                      min: 0,
                      max: 100,
                      onChanged: (_) => changes++,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.tap(find.text('20'));
      await tester.pumpAndSettle();
      final dialog = tester.element(find.byType(WeekoDialog));
      show.value = false;
      await tester.pump();
      Navigator.of(dialog).pop<double>(60);
      await tester.pumpAndSettle();
      expect(changes, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
