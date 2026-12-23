import 'dart:io';
import 'dart:ui' as ui;

import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/custom_height_widget.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/models/common/account_type.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/pages/home/controller.dart';
import 'package:PiliPlus/pages/home/view.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/search/view.dart';
import 'package:PiliPlus/pages/search/widgets/search_text.dart';
import 'package:PiliPlus/router/layered_page_transition.dart';
import 'package:PiliPlus/router/search_expansion.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _Home extends HomeController {
  @override
  // ignore: must_call_super
  void onInit() {
    hideTopBar = false;
    tabs = [];
    tabController = TabController(length: 0, vsync: this);
    enableSearchWord = true;
    defaultSearch.value = '首页提示词';
  }

  @override
  void onClose() {
    tabController.dispose();
    super.onClose();
  }
}

class _Main extends MainController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  final pending = <String, (RequestOptions, RequestInterceptorHandler)>{};
  const history = '本地历史词条';
  final searchBar = find.byIcon(MdiIcons.magnify);
  final field = find.byType(TextField);

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('pili-home-search-');
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('setting');
    GStorage.historyWord = await Hive.openBox('history');
    GStorage.localCache = await Hive.openBox('cache');
    GStorage.userInfo = await Hive.openBox('user');
    await Accounts.init();
    Request();
    Request.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final path = options.path;
          if (path == Api.searchTrending || path == Api.searchRecommend) {
            pending[path] = (options, handler);
          } else if (path == Api.searchSuggest) {
            pending[options.queryParameters['term'] as String] = (
              options,
              handler,
            );
          } else {
            handler.resolve(
              Response(requestOptions: options, data: {'code': -1}),
            );
          }
        },
      ),
    );
  });

  setUp(() async {
    await GStorage.setting.clear();
    await GStorage.setting.put(SettingBoxKey.searchSuggestion, false);
    await GStorage.historyWord.put('cacheList', [history]);
  });

  void respond(String path, Map<String, dynamic> data) {
    final (options, handler) = pending.remove(path)!;
    handler.resolve(Response(requestOptions: options, data: data));
  }

  tearDown(() {
    for (final path in pending.keys.toList()) {
      respond(path, {'code': -1, 'message': '测试结束'});
    }
    Accounts.accountMode[AccountType.main.index] = AnonymousAccount();
    Get.reset();
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> start(
    WidgetTester tester, {
    bool reduceMotion = false,
    GlobalKey? frameKey,
    ThemeData? theme,
    bool wallpaper = false,
    bool syncBars = false,
  }) async {
    tester.view
      ..physicalSize = const Size(450, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    Get
      ..put(AccountService())
      ..put<MainController>(_Main())
      ..put<HomeController>(_Home());
    if (syncBars) {
      Get.find<MainController>().barOffset = 0.0.obs;
      Get.find<HomeController>().hideTopBar = true;
    }
    LayeredPageTransitions.install();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: theme,
        builder: (context, child) => RepaintBoundary(
          key: frameKey,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
        ),
        getPages: [
          GetPage(
            name: '/',
            page: () => ToolbarWallpaper(
              visible: wallpaper,
              child: const Material(child: HomePage()),
            ),
          ),
          GetPage(name: '/search', page: () => const SearchPage()),
          GetPage(name: '/loginPage', page: () => const Text('登录路由')),
          GetPage(
            name: '/member',
            page: () => Text('主页 ${Get.parameters['mid']}'),
          ),
          GetPage(
            name: '/searchResult',
            page: () => Text('结果 ${Get.parameters['keyword']}'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('search geometry is optional when the source icon is unmounted', (
    tester,
  ) async {
    final bar = GlobalKey();
    final prompt = GlobalKey();
    final icon = GlobalKey();
    Future<void> show(bool withIcon) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: Row(
            key: bar,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('搜索', key: prompt),
              if (withIcon) Icon(Icons.search, key: icon),
            ],
          ),
        ),
      ),
    );
    SearchExpansion? capture() => SearchExpansion.capture(
      context: bar.currentContext!,
      barKey: bar,
      promptKey: prompt,
      iconKey: icon,
      color: Colors.white,
      iconColor: Colors.black,
    );
    await show(false);
    expect(capture(), isNull);
    await show(true);
    expect(capture()!.icon, tester.getRect(find.byKey(icon)));
    final compact = SearchExpansion.capture(
      context: bar.currentContext!,
      barKey: bar,
      promptKey: null,
      iconKey: icon,
      color: Colors.white,
      iconColor: Colors.black,
    );
    expect(compact, isNotNull);
    expect(compact!.source.outerRect, tester.getRect(find.byKey(bar)));
    expect(compact.prompt.span.toPlainText(), isEmpty);
    expect(compact.icon, tester.getRect(find.byKey(icon)));
  });

  testWidgets('home toolbar tracks drag and animates settling and reversal', (
    tester,
  ) async {
    await start(tester, syncBars: true);
    final main = Get.find<MainController>();
    double reservedExtent() => tester
        .widget<ScrollUnderToolbar>(
          find.byType(ScrollUnderToolbar),
        )
        .extent;
    final expanded = reservedExtent();
    final collapsed = expanded - Style.topBarHeight;
    double extent() =>
        collapsed + tester.getSize(find.byType(CustomHeightWidget)).height;
    main.barOffset!.value = 16;
    await tester.pump();
    expect(extent(), expanded - 16);
    expect(reservedExtent(), expanded);
    main
      ..bottomBarSettling.value = true
      ..barOffset!.value = Style.topBarHeight;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final midway = extent();
    expect(midway, inExclusiveRange(collapsed, expanded - 16));
    expect(reservedExtent(), expanded);
    main.barOffset!.value = 0;
    await tester.pump();
    expect(extent(), closeTo(midway, .001));
    await tester.pumpAndSettle();
    expect(extent(), expanded);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'expanded home toolbar keeps glass and readable search in $brightness',
      (
        tester,
      ) async {
        final colors = ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: brightness,
        );
        await start(
          tester,
          wallpaper: true,
          theme: ThemeData.from(colorScheme: colors).copyWith(
            extensions: [AdvancedMaterials.theme(colors, enabled: true)],
          ),
        );
        final blur = find.byType(MxContinuousBlurStack);
        final backdrop = tester.widget<MxContinuousBlurStack>(blur);
        expect(backdrop.progress, 1);
        expect(backdrop.featherExtent, 12);
        final toolbar = tester.widget<ScrollUnderToolbar>(
          find.byType(ScrollUnderToolbar),
        );
        expect(tester.getSize(blur).height, toolbar.extent);
        final gradient =
            ((backdrop.overlay as DecoratedBox).decoration as BoxDecoration)
                    .gradient!
                as LinearGradient;
        expect(
          gradient.stops![1],
          closeTo(1 - backdrop.featherExtent / toolbar.extent, 1e-6),
        );
        expect(gradient.colors.last.a, 0);
        expect(find.byType(BackdropFilter), findsOneWidget);
        final capsule = tester
            .element(searchBar)
            .findAncestorWidgetOfExactType<Material>()!
            .color!;
        expect(capsule.a, lessThan(1));
        final fill = Color.alphaBlend(
          capsule,
          colors.surface,
        ).computeLuminance();
        final label = tester
            .widget<Text>(find.text('搜索视频、UP主'))
            .style!
            .color!
            .computeLuminance();
        expect(
          brightness == Brightness.dark
              ? (label + .05) / (fill + .05)
              : (fill + .05) / (label + .05),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  }

  testWidgets('home controls align at 40 dp with 48 dp action targets', (
    tester,
  ) async {
    await start(tester);
    tester.view.physicalSize = const Size(320, 800);
    Get.find<MainController>()
      ..msgBadgeMode = .number
      ..msgUnReadCount.value = '5'
      ..accountService.isLogin.value = true;
    await tester.pumpAndSettle();

    Finder surface(Finder child) => find.byWidget(
      tester.element(child).findAncestorWidgetOfExactType<Material>()!,
    );
    final search = surface(searchBar);
    final bell = surface(find.byIcon(Icons.notifications_none));
    final avatar = surface(find.byType(NetworkImgLayer));
    final rowY = tester.getCenter(search).dy;
    expect(tester.getSize(search).height, 40);
    for (final control in [bell, avatar]) {
      expect(tester.getSize(control), const Size.square(40));
      expect(tester.getCenter(control).dy, rowY);
    }
    expect(tester.getSize(find.byTooltip('消息')), const Size.square(48));
    expect(tester.getSize(find.bySemanticsLabel('我的')), const Size.square(48));
    expect(find.text('5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'avatar opens login or the live main UID, with no duplicate push',
    (tester) async {
      await start(tester);
      await tester.tap(find.byTooltip('点击登录'));
      await tester.pumpAndSettle();
      expect(find.text('登录路由'), findsOneWidget);
      Get.back<void>();
      await tester.pumpAndSettle();

      for (final uid in ['101', '202']) {
        Accounts.accountMode[AccountType.main.index] = LoginAccount.fromJson({
          'cookies': {'DedeUserID': uid},
          'buvid': 'fixture',
        });
        Get.find<AccountService>().isLogin.value = true;
        await tester.pump();
        final avatar = find.bySemanticsLabel('我的');
        await tester.tap(avatar);
        await tester.tap(avatar, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.text('主页 $uid'), findsOneWidget);
        Get.back<void>();
        await tester.pumpAndSettle();
        expect(searchBar, findsOneWidget);
        expect(Get.find<MainController>().selectedIndex.value, 0);
      }
    },
  );

  testWidgets(
    'home search focuses during entry and remains continuous with the keyboard',
    (tester) async {
      await start(tester);
      final source = tester.getRect(searchBar);
      await tester.tap(searchBar);
      await tester.pump();
      expect(find.byType(TextField, skipOffstage: false), findsOneWidget);
      final results = find.descendant(
        of: find.byType(SearchPage, skipOffstage: false),
        matching: find.byType(CustomScrollView, skipOffstage: false),
        skipOffstage: false,
      );
      expect(results, findsNothing);
      await tester.pump();
      expect(results, findsOneWidget);
      final route = ModalRoute.of(tester.element(field))!;
      expect(route.settings.arguments, isA<SearchExpansion>());
      expect(route.transitionDuration, const Duration(milliseconds: 280));
      expect(
        route.reverseTransitionDuration,
        const Duration(milliseconds: 230),
      );
      expect(route.animation!.isCompleted, isFalse);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(
        find.ancestor(of: searchBar, matching: find.byType(ImageFiltered)),
        findsNothing,
      );
      expect(
        (route.settings.arguments as SearchExpansion).viewport,
        const Size(450, 800),
      );
      final panel = find.byWidgetPredicate(
        (w) => w is ClipRRect && w.clipper != null,
      );
      RRect bounds() => tester
          .widget<ClipRRect>(panel)
          .clipper!
          .getClip(const Size(450, 800));
      expect(bounds().outerRect.contains(source.center), isTrue);
      expect(bounds().outerRect.height, 40);
      expect(bounds().tlRadiusX, 20);
      expect(tester.getRect(searchBar), source);
      final originalPanel = bounds();
      await tester.pump(const Duration(milliseconds: 30));
      final step1 = bounds();
      expect(step1.left, lessThan(originalPanel.left));
      expect(step1.top, originalPanel.top);
      expect(step1.right, greaterThan(originalPanel.right));
      expect(step1.bottom, originalPanel.bottom);
      await tester.pump(const Duration(milliseconds: 30));
      final step2 = bounds();
      expect(step2.left, lessThan(step1.left));
      expect(step2.top, step1.top);
      expect(step2.right, greaterThan(step1.right));
      expect(step2.bottom, greaterThan(step1.bottom));
      expect(step2.outerRect.contains(source.center), isTrue);
      await tester.pump(const Duration(milliseconds: 40));
      final step3 = bounds();
      expect(step3.left, greaterThanOrEqualTo(0));
      expect(step3.right, lessThanOrEqualTo(450));
      expect(step3.top, lessThan(step2.top));
      expect(step3.bottom, greaterThan(step2.bottom));
      expect(step3.tlRadiusX, lessThan(originalPanel.tlRadiusX));
      final beforeInsets = bounds();
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pump();
      expect(bounds(), beforeInsets);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 120);
      await tester.pump();
      await tester.tapAt(source.center);
      final midway = bounds();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(bounds(), midway);
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      tester.view.resetViewInsets();
      respond(Api.searchTrending, {'code': -1, 'message': '测试超时'});
      respond(Api.searchRecommend, {'code': -1, 'message': '测试超时'});
      await tester.pump();

      await tester.tap(searchBar);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 238));
      final entering = ModalRoute.of(tester.element(field))!;
      final expansion = entering.settings.arguments! as SearchExpansion;
      final iconFades = find.ancestor(
        of: find.byKey(expansion.submitIconKey),
        matching: find.byType(FadeTransition),
      );
      expect(
        tester
            .widgetList<FadeTransition>(iconFades)
            .map((fade) => fade.opacity.value),
        contains(0.0),
      );
      final fieldFades = find.ancestor(
        of: field,
        matching: find.byType(FadeTransition),
      );
      expect(
        tester
            .widgetList<FadeTransition>(fieldFades)
            .map((fade) => fade.opacity.value),
        contains(0.0),
      );
      await tester.pump(const Duration(milliseconds: 41));
      expect(
        tester
            .widgetList<FadeTransition>(fieldFades)
            .map((fade) => fade.opacity.value),
        everyElement(1.0),
      );
      expect(
        ModalRoute.of(tester.element(field))!.animation!.isCompleted,
        isFalse,
      );
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(
        (tester.widget<TextField>(field).decoration!.hint as Text).data,
        '首页提示词',
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pump();
      await tester.tap(find.byType(MxBackIsland));
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(searchBar, findsOneWidget);
    },
  );

  testWidgets('slow discovery does not move history or block its selection', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(searchBar);
    await tester.pumpAndSettle();
    expect(
      pending.keys,
      containsAll([Api.searchTrending, Api.searchRecommend]),
    );
    final chip = find.byWidgetPredicate(
      (w) => w is SearchText && w.text == history,
    );
    final before = tester.getRect(chip);
    respond(Api.searchRecommend, {'code': -1, 'message': '弱网失败'});
    await tester.pumpAndSettle();
    expect(tester.getRect(chip), before);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('结果 $history'), findsOneWidget);
    respond(Api.searchTrending, {
      'code': 0,
      'data': {
        'list': [
          {'keyword': '稍后到达的热搜'},
        ],
      },
    });
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, history);
    expect(tester.getRect(chip), before);
    expect(find.text('稍后到达的热搜'), findsOneWidget);
  });

  testWidgets('submitted search folds back into the home search bar', (
    tester,
  ) async {
    await tester.runAsync(
      () => GStorage.setting.putAll({
        SettingBoxKey.coverPageTransition: true,
        SettingBoxKey.recordSearchHistory: false,
      }),
    );
    await start(tester);
    final source = tester.getRect(searchBar);
    await tester.tap(searchBar);
    await tester.pumpAndSettle();

    const keyword = '搜索转场回归';
    await tester.enterText(field, keyword);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('结果 $keyword'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, keyword);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final clip = find.ancestor(
      of: field,
      matching: find.byWidgetPredicate(
        (w) => w is ClipRRect && w.clipper != null,
      ),
    );
    expect(clip, findsOneWidget);
    final bounds = tester
        .widget<ClipRRect>(clip)
        .clipper!
        .getClip(
          const Size(450, 800),
        );
    expect(bounds.bottom, lessThan(800));
    expect(bounds.contains(source.center), isTrue);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(tester.getRect(searchBar), source);
  });

  for (final advanced in [true, false]) {
    testWidgets(
      'search underlay only dims during transition, advanced=$advanced',
      (tester) async {
        await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.advancedMaterials, advanced),
        );
        await start(tester);
        await tester.tap(searchBar);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final filters = find.byType(ImageFiltered, skipOffstage: false);
        final dim = find.byWidgetPredicate(
          (widget) =>
              widget is ColoredBox &&
              widget.color.r == 0 &&
              widget.color.g == 0 &&
              widget.color.b == 0 &&
              widget.color.a > 0 &&
              widget.color.a <= 0.06,
          skipOffstage: false,
        );
        expect(filters, findsNothing);
        expect(dim, findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(dim, findsOneWidget);
        await tester.pumpAndSettle();
        expect(filters, findsNothing);
        expect(dim, findsNothing);
        await tester.tap(searchBar);
        await tester.pumpAndSettle();
        expect(field, findsOneWidget);
        expect(filters, findsNothing);
      },
    );
  }

  testWidgets(
    'painted nonempty prompt survives the first frame and interruption',
    (tester) async {
      final frameKey = GlobalKey();
      await start(tester, frameKey: frameKey);
      final box = tester.getRect(find.text('搜索视频、UP主'));
      final boundary =
          frameKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      Future<Set<int>> promptInk() async => (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final width = image.width;
        image.dispose();
        return {
          for (int y = box.top.floor(); y < box.bottom.ceil(); y++)
            for (int x = box.left.floor(); x < box.left.floor() + 105; x++)
              if (pixels.getUint8((y * width + x) * 4 + 1) < 190) y * width + x,
        };
      }))!;
      final original = await promptInk();
      expect(original.length, greaterThan(20));
      await tester.tap(searchBar);
      await tester.pump();
      await tester.pump();
      final first = await promptInk();
      expect(
        first.intersection(original).length,
        greaterThan(original.length * .9),
      );
      await tester.pump(const Duration(milliseconds: 75));
      expect((await promptInk()).length, greaterThan(20));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(await promptInk(), original);
      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'reduced motion keeps the normal route with empty history and recording off',
    (tester) async {
      await tester.runAsync(() async {
        await GStorage.setting.put(SettingBoxKey.recordSearchHistory, false);
        await GStorage.historyWord.delete('cacheList');
      });
      await start(tester, reduceMotion: true);
      await tester.tap(searchBar);
      await tester.pumpAndSettle();
      expect(
        ModalRoute.of(tester.element(field))!.transitionDuration,
        Duration.zero,
      );
      expect(find.text('搜索历史'), findsNothing);
      await tester.enterText(field, '新关键词');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('结果 新关键词'), findsOneWidget);
      expect(GStorage.historyWord.get('cacheList'), isNull);
    },
  );

  testWidgets('no-animation preference bypasses the source expansion', (
    tester,
  ) async {
    await tester.runAsync(
      () => GStorage.setting.put(
        SettingBoxKey.pageTransition,
        Transition.noTransition.index,
      ),
    );
    await start(tester);
    await tester.tap(searchBar);
    await tester.pumpAndSettle();
    expect(
      ModalRoute.of(tester.element(field))!.transitionDuration,
      Duration.zero,
    );
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
  });

  testWidgets(
    'rotation preserves search input and returns without a stale portrait clip',
    (tester) async {
      await start(tester);
      await tester.tap(searchBar);
      await tester.pumpAndSettle();
      await tester.enterText(field, '横竖屏输入');
      tester.view.physicalSize = const Size(800, 450);
      await tester.pumpAndSettle();
      expect(find.text('横竖屏输入'), findsOneWidget);
      expect(find.text('搜索历史'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        find.ancestor(of: field, matching: find.byType(FadeTransition)),
        findsWidgets,
      );
      await tester.pumpAndSettle();
      expect(field, findsNothing);
    },
  );

  testWidgets(
    'a late suggestion cannot replace the current query suggestions',
    (tester) async {
      await tester.runAsync(() async {
        await GStorage.setting.put(SettingBoxKey.searchSuggestion, true);
        await GStorage.localCache.putAll({
          LocalCacheKey.timeStamp: DateTime.now().millisecondsSinceEpoch,
          LocalCacheKey.mixinKey: 'fixture',
        });
      });
      await start(tester);
      await tester.tap(searchBar);
      await tester.pumpAndSettle();
      for (final query in ['先输入', '后输入']) {
        await tester.enterText(field, query);
        await tester.pump(const Duration(milliseconds: 210));
      }
      Map<String, dynamic> suggestions(String text) => {
        'code': 0,
        'data': {
          'result': {
            'tag': [
              {'term': text, 'name': text},
            ],
          },
        },
      };
      respond('后输入', suggestions('新联想'));
      await tester.pumpAndSettle();
      expect(find.text('新联想', findRichText: true), findsOneWidget);
      respond('先输入', suggestions('旧联想'));
      await tester.pumpAndSettle();
      expect(find.text('新联想', findRichText: true), findsOneWidget);
      expect(find.text('旧联想', findRichText: true), findsNothing);
    },
  );
}
