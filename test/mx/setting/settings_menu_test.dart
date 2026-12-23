import 'dart:io';
import 'dart:typed_data';

import 'package:PiliPlus/common/widgets/flutter/list_tile.dart' as setting_tile;
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/grouped_setting_list.dart';
import 'package:PiliPlus/mx/setting/setting_layout_config.dart';
import 'package:PiliPlus/mx/setting/setting_search_index.dart';
import 'package:PiliPlus/mx/setting/setting_search_view.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/pages/play_speed_set.dart';
import 'package:PiliPlus/pages/setting/view.dart';
import 'package:PiliPlus/pages/setting/widgets/slider_dialog.dart';
import 'package:PiliPlus/pages/settings_search/view.dart';
import 'package:PiliPlus/router/layered_page_transition.dart';
import 'package:PiliPlus/router/search_expansion.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Map<SettingType, List<SettingsModel>> models;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('pili-setting-menu-');
    appSupportDirPath = downloadPath = directory.path;
    GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
    GStorage.video = await Hive.openBox('video', bytes: Uint8List(0));
    GStorage.localCache = await Hive.openBox('localCache', bytes: Uint8List(0));
    Accounts.account = await Hive.openBox<LoginAccount>(
      'account',
      bytes: Uint8List(0),
    );
    models = {for (final type in settingLayout.keys) type: type.settings};
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('230 catalogue keys are unique and all current models are grouped', () {
    expect(settingLayout, hasLength(9));
    final declaredKeys = settingLayout.values
        .expand((groups) => groups)
        .expand((group) => group.keys)
        .toList();
    expect(declaredKeys, hasLength(230));
    expect(declaredKeys.toSet(), hasLength(230));

    for (final (type, items) in models.entries.map((e) => (e.key, e.value))) {
      final grouped = groupSettings(type, items);
      expect(
        grouped.map((group) => group.spec.title),
        isNot(contains('更多选项')),
        reason:
            '${type.name}: ${grouped.last.items.map((item) => settingKey(type, item))}',
      );
      expect(grouped.expand((group) => group.items), unorderedEquals(items));
      expect(
        items.map((item) => settingKey(type, item)).toSet(),
        hasLength(items.length),
      );
    }
    expect(
      groupSettings(
        .styleSetting,
        models[SettingType.styleSetting]!,
      ).first.items.take(5).map((item) => item.effectiveTitle),
      ['主题模式', '纯黑主题', '应用主题', '自定义背景', 'App字体设置'],
    );
  });

  test('new models fall back and restart labels combine both sources', () {
    const unknown = NormalModel(title: '未来新增的设置');
    const nativeFlag = SwitchModel(
      title: '开关 A',
      setKey: SettingBoxKey.enableHttp2,
      needReboot: true,
    );
    const externalFlag = NormalModel(title: '最大缓存大小');
    final items = [unknown, nativeFlag, externalFlag];
    final groups = groupSettings(.extraSetting, items);
    expect(groups.last.spec.title, '更多选项');
    expect(groups.last.items, [unknown]);
    expect(
      groups.take(2).expand((group) => group.items),
      unorderedEquals([nativeFlag, externalFlag]),
    );
    expect(settingNeedsRestart(.extraSetting, nativeFlag), isTrue);
    expect(settingNeedsRestart(.extraSetting, externalFlag), isTrue);
    expect(settingNeedsRestart(.extraSetting, unknown), isFalse);
    final manualFlags = [
      for (final entry in models.entries)
        for (final model in entry.value)
          if ((model is NormalModel || model is PopupModel) &&
              settingNeedsRestart(entry.key, model))
            model,
    ];
    expect(manualFlags, hasLength(1));
  });

  test('search indexes options, multiple terms, aliases and tools', () {
    final index = MxSettingSearchIndex({
      ...models,
      .playSetting: [
        ...models[SettingType.playSetting]!,
        if (models[SettingType.playSetting]!.every(
          (model) => settingKey(.playSetting, model) != SettingBoxKey.autoPiP,
        ))
          const SwitchModel(title: '后台画中画', setKey: SettingBoxKey.autoPiP),
      ],
      .styleSetting: [
        ...models[SettingType.styleSetting]!,
        if (!Platform.isAndroid) const NormalModel(title: '屏幕帧率'),
      ],
    });
    List<String> keys(String query) =>
        index.search(query).map((entry) => entry.key).toList();
    expect(keys('跟随系统'), contains('styleSetting:主题模式'));
    expect(keys('主题 夜间'), contains('styleSetting:主题模式'));
    expect(keys('  播放器 PIP '), contains(SettingBoxKey.autoPiP));
    expect(keys('120'), contains('displayModeSetting:设置'));
    expect(keys('mpv 时长'), contains('videoSetting:缓冲时长'));
    expect(keys('清缓存').first, clearCacheKey);
    expect(keys('隐藏BV号'), contains(SettingBoxKey.hideBvid));
    expect(keys('AV号'), contains(SettingBoxKey.hideAvid));
    expect(keys('首页 双数'), contains('recommendSetting:下拉刷新视频数量'));
    expect(keys('三点 缓存'), contains('recommendSetting:首页视频菜单'));
    expect(keys('webdav 导出'), contains('webdavSetting:备份设置'));
    expect(keys('备份 登录'), contains('about:导入/导出登录信息'));
    expect(keys('检查更新'), contains('about:检查 MX 版更新'));
    expect(keys('崩溃 日志'), contains('about:错误日志'));
    expect(keys('注销'), contains('account:logout'));
    expect(keys('柔和色'), contains('colorSetting:柔和动态色'));
    expect(keys('半透明'), contains('colorSetting:材质不透明度'));
    expect(keys('长按倍速'), contains('playSpeedSet:动态长按倍速'));
    expect(keys('全屏SC'), contains('fullScreenSC:设置'));
    expect(keys('实时预览 位置布局'), contains('playSetting:全屏控件'));
    expect(keys('竖屏'), contains('recommendSetting:过滤竖屏视频'));
    expect(keys('点赞率'), contains('recommendSetting:最低点赞率'));
    expect(keys('分区关键词'), contains('recommendSetting:分区关键词'));
    expect(keys('匿名搜索'), contains(SettingBoxKey.anonymousSearch));
    if (Platform.isAndroid) {
      expect(keys('链接关联'), contains('extraSetting:打开受支持的链接'));
    }
    expect(keys('观影时长').first, 'privacySetting:观影统计');
    expect(keys('   '), isEmpty);
    expect(keys('完全无关的词'), isEmpty);
  });

  testWidgets(
    'advanced rows collapse by default and highlight scrolls into view',
    (tester) async {
      tester.view.physicalSize = const Size(375, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const items = [
        NormalModel(title: '默认画质'),
        NormalModel(title: '默认音质'),
        NormalModel(title: '蜂窝网络画质'),
        NormalModel(title: '蜂窝网络音质'),
        NormalModel(title: '直播默认画质'),
        NormalModel(title: '首选解码格式'),
        NormalModel(title: '缓冲大小'),
        NormalModel(title: '视频同步'),
      ];
      Widget menu([String? highlight]) => MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: MxGroupedSettingList(
            type: .videoSetting,
            padding: const EdgeInsets.all(12),
            groups: groupSettings(.videoSetting, items),
            highlightKey: highlight,
          ),
        ),
      );
      await tester.pumpWidget(menu());
      expect(find.text('展开查看 2 项进阶设置'), findsOneWidget);
      expect(find.text('缓冲大小'), findsNothing);
      await tester.pumpWidget(menu('videoSetting:缓冲大小'));
      await tester.pumpAndSettle();
      expect(find.byType(MxSettingHighlight), findsOneWidget);
      expect(find.text('缓冲大小').hitTestable(), findsOneWidget);
      expect(tester.getCenter(find.text('缓冲大小')).dy, lessThan(320));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'search offers shortcuts, a friendly empty state and target navigation',
    (tester) async {
      addTearDown(Get.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          home: const SettingsSearchPage(),
          getPages: [
            GetPage(name: '/playSpeedSet', page: () => const PlaySpeedPage()),
          ],
        ),
      );
      try {
        expect(find.text('推荐搜索'), findsOneWidget);
        expect(find.text('常用设置'), findsOneWidget);
        final field = find.byType(TextField);
        await tester.enterText(field, '完全无关的词');
        await tester.pumpAndSettle();
        expect(find.text('没有找到匹配的设置'), findsOneWidget);
        await tester.enterText(field, '缓冲大小');
        await tester.pumpAndSettle();
        expect(find.text('音视频设置 › mpv 缓冲与同步'), findsWidgets);
        await tester.tap(find.byTooltip('前往音视频设置定位缓冲大小'));
        await tester.pumpAndSettle();
        expect(find.byType(CommonSetting), findsOneWidget);
        expect(find.byType(MxSettingHighlight), findsOneWidget);
        expect(find.text('缓冲大小').hitTestable(), findsOneWidget);
        Get.back<void>();
        await tester.pumpAndSettle();
        await tester.enterText(field, '长按倍速');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, '长按倍速'));
        await tester.pumpAndSettle();
        expect(find.byType(PlaySpeedPage), findsOneWidget);
        expect(find.byType(MxSettingHighlight), findsOneWidget);
        expect(find.text('动态长按倍速').hitTestable(), findsOneWidget);
        Get.back<void>();
        await tester.pumpAndSettle();
        await tester.enterText(field, 'webdav 导出');
        await tester.pumpAndSettle();
        await tester.tap(find.text('WebDAV 备份设置'));
        await tester.pumpAndSettle();
        expect(find.byType(MxSettingHighlight), findsOneWidget);
        expect(find.text('备份设置').hitTestable(), findsOneWidget);
        final input = tester.widget<TextField>(
          find.widgetWithText(TextField, '地址'),
        );
        final border = input.decoration!.enabledBorder! as ShapedInputBorder;
        expect((border.shape as G2ShapeBorder).radius, 12);
        expect(border.borderSide.color.a, closeTo(.15, .001));
        expect(
          tester.getSize(find.widgetWithText(TextButton, '备份设置')).height,
          greaterThanOrEqualTo(48),
        );
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets('section heading is outside a flat G2 tonal card', (
    tester,
  ) async {
    const pureBlack = ColorScheme.dark(surface: Colors.black);
    const base = Color(0xff15171c);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: pureBlack,
          cardTheme: const CardThemeData(color: base),
          extensions: [
            SurfaceMaterialTheme(
              enabled: true,
              builder: (_, _, material) => material,
            ),
          ],
        ),
        home: const Scaffold(
          body: WeekoSection(title: '区块标题', child: Text('区块内容')),
        ),
      ),
    );
    final card = find.byType(WeekoCard);
    final heading = find.text('区块标题');
    expect(find.descendant(of: card, matching: heading), findsNothing);
    expect(
      tester.getRect(heading).bottom,
      lessThan(tester.getTopLeft(card).dy),
    );
    expect(
      tester.widget<Text>(heading).style!.color,
      pureBlack.onSurfaceVariant,
    );
    final surface = tester.widget<Material>(
      find.descendant(of: card, matching: find.byType(Material)),
    );
    final shape = surface.shape! as G2ShapeBorder;
    expect(shape.radius, 22);
    expect(shape.side, BorderSide.none);
    expect(surface.elevation, 0);
    expect(surface.shadowColor, Colors.transparent);
    expect(surface.color, WeekoStyle.tonal(base, pureBlack.primary, .06));
  });

  testWidgets(
    'original controls display the restart badge inside their title',
    (tester) async {
      final popup = models[SettingType.styleSetting]!.singleWhere(
        (model) => settingKey(.styleSetting, model) == 'styleSetting:默认启动页',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const MxSettingRow(
                  type: .extraSetting,
                  model: NormalModel(
                    title: '最大缓存大小',
                    subtitle: '缓存设置',
                    leading: Icon(Icons.storage),
                  ),
                ),
                const MxSettingRow(
                  type: .extraSetting,
                  model: SwitchModel(
                    title: '开关',
                    setKey: 'test-restart',
                    needReboot: true,
                    leading: Icon(Icons.tune),
                  ),
                ),
                MxSettingRow(type: .styleSetting, model: popup),
              ],
            ),
          ),
        ),
      );
      final tiles = tester.widgetList<setting_tile.ListTile>(
        find.byType(setting_tile.ListTile),
      );
      expect(tiles, hasLength(3));
      expect(tiles.map((tile) => tile.leading), everyElement(isNull));
      for (final tile in tiles.take(2)) {
        final title = tile.title;
        final content = title is KeyedSubtree ? title.child : title;
        expect(content, isA<Row>());
        expect((content! as Row).children.last, isA<WeekoInlineBadge>());
        expect(tile.contentPadding, WeekoStyle.rowPadding);
      }
      expect(find.byType(WeekoInlineBadge), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'navigation highlight fades over 1.8 seconds and respects reduced motion',
    (tester) async {
      Widget page(bool reduced) => MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: Scaffold(
              body: MxSettingHighlight(
                key: ValueKey(reduced),
                child: const Text('目标位置'),
              ),
            ),
          ),
        ),
      );
      double alpha() => tester
          .widget<Material>(
            find.descendant(
              of: find.byType(MxSettingHighlight),
              matching: find.byType(Material),
            ),
          )
          .color!
          .a;
      await tester.pumpWidget(page(false));
      final initial = alpha();
      expect(initial, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 900));
      expect(alpha(), allOf(greaterThan(0), lessThan(initial)));
      await tester.pump(const Duration(milliseconds: 900));
      expect(alpha(), 0);
      await tester.pumpAndSettle();

      await tester.pumpWidget(page(true));
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(alpha(), initial);
    },
  );

  testWidgets('slider dialog keeps the value and uses flat 48dp actions', (
    tester,
  ) async {
    double? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(visualDensity: VisualDensity.compact),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                selected = await showDialog<double>(
                  context: context,
                  builder: (_) => const SliderDialog(
                    value: 2,
                    title: Text('滑块'),
                    min: 0,
                    max: 4,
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
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect((dialog.shape! as G2ShapeBorder).radius, 24);
    final cancel = find.widgetWithText(TextButton, '取消');
    final confirm = find.widgetWithText(TextButton, '确定');
    for (final button in [cancel, confirm]) {
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      final style = tester.widget<TextButton>(button).style!;
      expect(style.elevation!.resolve({}), 0);
      expect((style.shape!.resolve({})! as G2ShapeBorder).radius, 12);
    }
    expect(tester.getCenter(cancel).dx, lessThan(tester.getCenter(confirm).dx));
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home switches to two panes at 680 pixels', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(375, 800);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: const TextScaler.linear(1.4),
          ),
          child: child!,
        ),
        home: const SettingPage(),
      ),
    );
    expect(find.byType(CommonSetting), findsNothing);
    expect(find.text('自定义背景'), findsOneWidget);
    expect(
      tester.getCenter(find.text('默认画质')).dy,
      greaterThan(tester.getCenter(find.text('主题配色')).dy),
    );
    tester.view.physicalSize = const Size(679, 480);
    await tester.pumpAndSettle();
    expect(find.byType(CommonSetting), findsNothing);
    tester.view.physicalSize = const Size(680, 480);
    await tester.pumpAndSettle();
    expect(find.byType(CommonSetting), findsOneWidget);
    expect(find.text('核心播放'), findsOneWidget);
    expect(find.text('播放器设置'), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('frequent rows rank before more recent single taps', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(406, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => GStorage.localCache.delete(LocalCacheKey.settingUsage));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MxSettingUsage(SettingBoxKey.hideBvid, child: Text('BV')),
              MxSettingUsage(SettingBoxKey.hideAvid, child: Text('AV')),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('BV'));
    await tester.tap(find.text('BV'));
    await tester.tap(find.text('AV'));
    await tester.pumpWidget(const MaterialApp(home: SettingPage()));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('隐藏 BV 号')).dx,
      lessThan(tester.getTopLeft(find.text('隐藏 AV 号')).dx),
    );
    expect(find.text('主题配色'), findsOneWidget);
  });

  testWidgets('phone home has two shortcut rows and compact categories', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(406, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: SettingPage()));
    final centers = [
      for (final label in ['主题配色', '自定义背景', '默认画质', '倍速设置', '空降助手', '清除缓存'])
        tester.getCenter(find.text(label)),
    ];
    expect(centers.take(3).map((center) => center.dy).toSet(), hasLength(1));
    expect(centers.skip(3).map((center) => center.dy).toSet(), hasLength(1));
    expect(centers[3].dy, greaterThan(centers[0].dy));
    expect(tester.getSize(find.widgetWithText(ListTile, '播放器')).height, 52);
    final appearance = find.ancestor(
      of: find.text('外观'),
      matching: find.byType(WeekoSection),
    );
    expect(tester.widget<WeekoSection>(appearance).title, '界面与浏览');
    expect(find.text('推荐流').hitTestable(), findsOneWidget);
    expect(find.text('评论').hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.text('关于与维护'));
    await tester.pumpAndSettle();
    expect(find.text('关于与维护').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings app bar has no group menu and sections still fold', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(406, 600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: CommonSetting(settingType: .playSetting)),
    );
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.actions, isNull);
    expect(find.text('核心播放').hitTestable(), findsOneWidget);
    final advanced = find.text('进阶与实验');
    await tester.ensureVisible(advanced);
    await tester.pumpAndSettle();
    expect(advanced.hitTestable(), findsOneWidget);
    final tile = tester.widget<ExpansionTile>(find.byType(ExpansionTile));
    expect(tile.initiallyExpanded, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'settings search aligns its prompt and can pop while the keyboard closes',
    (tester) async {
      tester.view
        ..physicalSize = const Size(420, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(Get.reset);

      Future<void> launchSearch({bool reduceMotion = false}) async {
        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
        LayeredPageTransitions.install();
        await tester.pumpWidget(
          GetMaterialApp(
            key: ValueKey(reduceMotion),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reduceMotion),
              child: child!,
            ),
            getPages: [
              GetPage(name: '/', page: () => const SettingPage()),
              GetPage(
                name: '/settingsSearch',
                page: () => const SettingsSearchPage(),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
      }

      await launchSearch();
      final sourcePrompt = find.text(kMxSettingSearchHint);
      expect(sourcePrompt, findsOneWidget);
      final sourceBox = tester.getRect(sourcePrompt);

      await tester.tap(sourcePrompt);
      await tester.pump();
      expect(find.byType(TextField, skipOffstage: false), findsOneWidget);
      expect(find.text('推荐搜索', skipOffstage: false), findsNothing);
      await tester.pump();
      expect(find.text('推荐搜索'), findsOneWidget);

      final fieldFinder = find.byType(TextField);
      final route = ModalRoute.of(tester.element(fieldFinder))!;
      expect(route.settings.arguments, isA<SearchExpansion>());
      final expansion = route.settings.arguments! as SearchExpansion;
      expect(route.transitionDuration, const Duration(milliseconds: 210));
      expect(expansion.prompt.span.toPlainText(), kMxSettingSearchHint);
      expect(expansion.viewport, const Size(420, 800));
      final panel = find.byWidgetPredicate(
        (w) => w is ClipRRect && w.clipper != null,
      );
      expect(panel, findsOneWidget);
      expect(tester.widget<TextField>(fieldFinder).focusNode!.hasFocus, isTrue);
      expect(route.animation!.isCompleted, isFalse);

      await tester.pump(const Duration(milliseconds: 80));
      final clip = tester
          .widget<ClipRRect>(panel)
          .clipper!
          .getClip(expansion.viewport);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pump();
      expect(
        tester.widget<ClipRRect>(panel).clipper!.getClip(expansion.viewport),
        clip,
      );
      expect(route.animation!.isCompleted, isFalse);

      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(fieldFinder).focusNode!.hasFocus, isTrue);
      final targetHint = tester.widget<Text>(
        find.descendant(
          of: fieldFinder,
          matching: find.text(kMxSettingSearchHint),
        ),
      );
      expect(targetHint.data, kMxSettingSearchHint);

      tester.view.viewInsets = const FakeViewPadding(bottom: 120);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(fieldFinder, findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(tester.getRect(sourcePrompt), sourceBox);
      tester.view.resetViewInsets();

      await launchSearch(reduceMotion: true);
      await tester.tap(find.text(kMxSettingSearchHint));
      await tester.pumpAndSettle();
      expect(
        ModalRoute.of(tester.element(find.byType(TextField)))!
            .transitionDuration,
        Duration.zero,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
