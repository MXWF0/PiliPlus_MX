import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/models/common/theme/palette_style.dart';
import 'package:PiliPlus/models/common/theme/theme_color_type.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_popover_menu.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/mall/toolbar_actions.dart';
import 'package:PiliPlus/pages/setting/widgets/popup_item.dart';
import 'package:PiliPlus/utils/soft_dynamic_colors.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flex_seed_scheme/flex_seed_scheme.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
  });

  tearDownAll(() async {
    await Hive.close();
  });

  ThemeData buildTheme({bool glass = true, Brightness brightness = Brightness.light}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFFB7299),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [AdvancedMaterials.theme(scheme, enabled: glass)],
    );
  }

  testWidgets('tabbed toolbar interpolates list overlap and fades through the title', (tester) async {
    final tabs = TabController(length: 2, vsync: tester);
    final scroll = ScrollController();
    addTearDown(tabs.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: MxTabbedToolbar(
        title: const Text('分组'),
        tabs: TabBar(controller: tabs, tabs: const [Tab(text: '甲'), Tab(text: '乙')]),
        pages: [
          for (int i = 0; i < 2; i++)
            CustomScrollView(controller: i == 0 ? scroll : null, slivers: const [
              ToolbarInsetSliver(),
              SliverToBoxAdapter(child: SizedBox(height: 1600)),
            ]),
        ],
      )),
    ));
    final gradient = MxProgressiveBlurBackdrop.toolbarGradient(tester.element(find.text('分组')));
    final alpha = gradient.colors.map((color) => color.a).toList();
    expect(alpha.last, 0);
    for (var i = 1; i < alpha.length; i++) {
      expect(alpha[i], lessThan(alpha[i - 1]));
    }
    scroll.jumpTo(180);
    await tester.pumpAndSettle();
    double progress() => tester.widget<MxContinuousBlurStack>(find.byType(MxContinuousBlurStack)).progress;
    expect(progress(), 1);
    tabs.animateTo(1, duration: const Duration(milliseconds: 300), curve: Curves.linear);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(progress(), closeTo(.5, .05));
    await tester.pumpAndSettle();
    expect(find.byType(MxContinuousBlurStack), findsNothing);
  });

  testWidgets('collection toolbar stays pinned and interactive on narrow screens', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 680)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: CustomScrollView(
          slivers: [
            MxCollectionHeader(
              expandedHeight: 183,
              title: const Text('很长的收藏夹名称', maxLines: 1, overflow: TextOverflow.ellipsis),
              flexibleSpace: const FlexibleSpaceBar(background: Text('封面')),
              actions: [
                MxIslandAction(icon: const Icon(Icons.search), onPressed: () => taps++),
                const MxIslandAction(icon: Icon(Icons.share)),
                IconButton(icon: const Icon(Icons.sort), onPressed: () {}),
                for (var i = 0; i < 2; i++)
                  PopupMenuButton<int>(itemBuilder: (_) => const [
                    PopupMenuItem(value: 1, child: Text('菜单')),
                  ]),
              ],
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 1200)),
          ],
        ),
      ),
    ));
    final button = find.byIcon(Icons.search);
    final before = tester.getCenter(button);
    final filters = find.byType(BackdropFilter).evaluate().length;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -280));
    await tester.pumpAndSettle();
    expect(tester.getCenter(button), before);
    expect(find.byType(BackdropFilter).evaluate().length, greaterThan(filters));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('fallback feather blurs the top without erasing the backdrop', (
    tester,
  ) async {
    final boundary = GlobalKey();
    const overlay = SizedBox.expand(key: ValueKey('scrim'));
    Future<void> show(double radius) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: boundary,
            child: SizedBox(
              width: 200,
              height: 100,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Row(
                    children: [
                      Expanded(
                        child: ColoredBox(
                          color: Colors.black,
                          child: SizedBox.expand(),
                        ),
                      ),
                      Expanded(
                        child: ColoredBox(
                          color: Colors.white,
                          child: SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                  MxContinuousBlurStack(
                    progress: 1,
                    blurRadius: radius,
                    featherExtent: 60,
                    overlay: overlay,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await show(18);
    expect(
      tester.widget<BackdropFilter>(find.byType(BackdropFilter)).blendMode,
      BlendMode.srcOver,
    );
    final bytes = (await tester.runAsync(() async {
      final box = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(boundary),
      );
      final image = await box.toImage();
      try {
        return await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      } finally {
        image.dispose();
      }
    }))!;
    int pixel(int x, int y, int channel) =>
        bytes.getUint8((y * 200 + x) * 4 + channel);
    expect(pixel(99, 10, 0), greaterThan(0));
    expect(pixel(100, 10, 0), lessThan(255));
    expect(pixel(99, 99, 0), 0);
    expect(pixel(100, 99, 0), 255);
    expect(pixel(99, 99, 3), 255);
    await show(0);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byKey(const ValueKey('scrim')), findsOneWidget);
  });

  testWidgets('the menu selects only once even before its exit frame', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    var taps = 0;
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: Text('首页')),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                selected = await showMxPopoverMenu<int>(
                  context: context,
                  anchor: mxAnchorFromContext(context),
                  items: [
                    MxMenuOption(value: 1, label: '选中', onTap: () => taps++),
                  ],
                );
              },
              child: const Text('打开菜单'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开菜单'));
    await tester.pumpAndSettle();
    final tap = tester
        .widget<InkWell>(
          find.ancestor(of: find.text('选中'), matching: find.byType(InkWell)),
        )
        .onTap!;
    tap();
    tap();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(selected, 1);
    expect(find.text('打开菜单'), findsOneWidget);
    expect(navigator.currentState!.canPop(), isTrue);
  });

  testWidgets(
    'a nested trigger anchors in the root and clears a covered swipe',
    (tester) async {
      final root = GlobalKey<NavigatorState>();
      var closed = false;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: root,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 280,
                child: Navigator(
                  onGenerateRoute: (_) => MaterialPageRoute<void>(
                    builder: (_) => Center(
                      child: Builder(
                        builder: (context) => TextButton(
                          onPressed: () async {
                            await showMxPopoverMenu<int>(
                              context: context,
                              anchor: mxAnchorFromContext(context),
                              useRootNavigator: true,
                              items: const [
                                MxMenuOption(value: 1, label: '菜单行'),
                              ],
                            );
                            closed = true;
                          },
                          child: const Text('嵌套入口'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final trigger = find.byType(TextButton);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      final row = find.byType(MxPopoverMenuItem);
      final rowRect = tester.getRect(row);
      expect(rowRect.top, closeTo(tester.getCenter(trigger).dy + 12, 1));
      final drag = await tester.startGesture(rowRect.center);
      await drag.moveBy(const Offset(0, 35));
      root.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('覆盖页面')),
        ),
      );
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(find.text('覆盖页面'), findsOneWidget);
      root.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('嵌套入口'), findsOneWidget);
      expect(row, findsNothing);
    },
  );

  test('MxPopoverSpringCurve starts at 0, overshoots slightly, and settles at 1', () {
    const curve = MxPopoverSpringCurve();
    expect(curve.transform(0.0), 0.0);
    expect(curve.transform(1.0), 1.0);
    var peak = 0.0;
    for (var i = 1; i < 40; i++) {
      final value = curve.transform(i / 40.0);
      if (value > peak) peak = value;
    }
    expect(peak, greaterThan(1.0));
    expect(peak, lessThan(1.12));
  });

  testWidgets(
    'MxPopoverMenu opens from anchor, highlights selected, flips near bottom, and returns selection',
    (tester) async {
      tester.view
        ..physicalSize = const Size(400, 720)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? picked;
      final triggerKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(glass: true),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 16, bottom: 20),
                child: Builder(
                  key: triggerKey,
                  builder: (context) => ElevatedButton(
                    onPressed: () async {
                      picked = await showMxPopoverMenu<String>(
                        context: context,
                        anchor: mxAnchorFromContext(context),
                        selectedValue: 'b',
                        items: const [
                          MxMenuOption(value: 'a', label: '选项 A'),
                          MxMenuOption(value: 'b', label: '选项 B'),
                          MxMenuOption(value: 'c', label: '选项 C'),
                          MxMenuOption(value: 'd', label: '危险项', destructive: true),
                        ],
                      );
                    },
                    child: const Text('展开'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('展开'));
      await tester.pumpAndSettle();

      expect(find.byType(MxPopoverMenuItem), findsNWidgets(4));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      final panelRect = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Material && widget.shape is G2ShapeBorder,
        ),
      );
      final triggerRect = tester.getRect(find.byKey(triggerKey));
      expect(panelRect.bottom, lessThanOrEqualTo(triggerRect.center.dy));
      expect(panelRect.top, greaterThanOrEqualTo(12));
      expect(panelRect.right, lessThanOrEqualTo(388));

      await tester.tap(find.text('选项 C'));
      await tester.pumpAndSettle();
      expect(picked, 'c');
      expect(find.byType(MxPopoverMenuItem), findsNothing);
    },
  );

  testWidgets('MxPopoverMenu supports reduceMotion without animations', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(glass: false),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showMxPopoverMenu<int>(
                context: context,
                anchor: const Offset(200, 120),
                items: const [MxMenuOption(value: 1, label: '仅一项')],
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pump();
    final route = ModalRoute.of(tester.element(find.text('仅一项')))!;
    expect(route.transitionDuration, Duration.zero);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'PopupListTile shows trailing value and unfold_more arrow in WeekoRowStyle and selects via popover',
    (tester) async {
      var current = 'auto';
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(glass: true),
          home: Scaffold(
            body: WeekoRowStyle(
              child: StatefulBuilder(
                builder: (context, setInnerState) => PopupListTile<String>(
                  title: const Text('全屏方向'),
                  value: () => (
                    current,
                    current == 'auto' ? '按视频比例' : '始终横屏',
                  ),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'auto', child: Text('按视频比例')),
                    PopupMenuItem(value: 'land', child: Text('始终横屏')),
                  ],
                  onSelected: (val, refresh) {
                    setInnerState(() => current = val);
                    refresh();
                  },
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.unfold_more_rounded), findsOneWidget);
      expect(find.text('按视频比例'), findsOneWidget);

      await tester.tap(find.text('全屏方向'));
      await tester.pumpAndSettle();

      expect(find.byType(MxPopoverMenuItem), findsNWidgets(2));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      await tester.tap(find.text('始终横屏').last);
      await tester.pumpAndSettle();

      expect(current, 'land');
      expect(find.text('始终横屏'), findsOneWidget);
    },
  );

  testWidgets('MxCircleIsland and MxCapsuleIsland respond to tap with and without glass', (tester) async {
    var circleCount = 0;
    var capsuleCount = 0;
    for (final glass in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(glass: glass),
          home: Scaffold(
            body: Row(
              children: [
                MxCircleIsland(
                  tooltip: '返回',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => circleCount++,
                ),
                MxCapsuleIsland(
                  children: [
                    MxIslandAction(
                      tooltip: '搜索',
                      icon: const Icon(Icons.search),
                      onPressed: () => capsuleCount++,
                    ),
                    MxIslandAction(
                      tooltip: '更多',
                      icon: const Icon(Icons.more_vert),
                      onPressed: () => capsuleCount++,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('返回'));
      await tester.tap(find.byTooltip('搜索'));
      await tester.tap(find.byTooltip('更多'));
      await tester.pumpAndSettle();
    }
    expect(circleCount, 2);
    expect(capsuleCount, 4);
  });

  testWidgets(
    'MxProgressiveScaffold skips BackdropFilter at rest, feathers below the toolbar on scroll, and degrades cleanly when glass is off',
    (tester) async {
      tester.view
        ..physicalSize = const Size(400, 700)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Widget buildPage({required bool glass}) {
        return MaterialApp(
          theme: buildTheme(glass: glass),
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MxProgressiveScaffold(
                    title: const Text('测试二级页'),
                    body: ListView.builder(
                      padding: EdgeInsets.only(
                        top: MxProgressiveScaffold.topInsetOf(context),
                      ),
                      itemCount: 30,
                      itemBuilder: (_, index) => SizedBox(
                        height: 60,
                        child: Text('条目 $index'),
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('进入'),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildPage(glass: true));
      await tester.tap(find.text('进入'));
      await tester.pumpAndSettle();

      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(MxBackIsland), findsOneWidget);
      // 1 MxBackIsland BackdropFilter; progressive blur bands are skipped at rest.
      expect(find.byType(BackdropFilter), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -120));
      await tester.pumpAndSettle();
      // The fallback uses one feathered pass plus the back island. Its
      // fade starts after the toolbar, so dark thumbnails cannot hide text.
      expect(find.byType(BackdropFilter), findsNWidgets(2));
      final blur = find.byType(MxContinuousBlurStack);
      final feather = tester.widget<MxContinuousBlurStack>(blur).featherExtent;
      expect(feather, greaterThan(0));
      expect(tester.getBottomLeft(blur).dy - feather,
          closeTo(tester.getBottomLeft(find.byType(AppBar)).dy, .01));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(buildPage(glass: false));
      await tester.tap(find.text('进入'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
    },
  );

  testWidgets(
    'ScrollUnderToolbar renders 3 progressive blur bands without bottom border on scroll',
    (tester) async {
      final controller = TabController(length: 1, vsync: tester);
      addTearDown(controller.dispose);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(glass: true),
          home: Scaffold(
            body: ScrollUnderToolbar(
              extent: 96,
              controller: controller,
              underlaps: const {0},
              leadingSpaces: const {},
              backdropGradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.58, 1],
                colors: [
                  Colors.white,
                  Colors.white.withValues(alpha: 0.5),
                  Colors.transparent,
                ],
              ),
              toolbar: const SizedBox(height: 96),
              pages: [
                ListView.builder(
                  controller: scroll,
                  itemExtent: 80,
                  itemCount: 30,
                  itemBuilder: (_, index) => Text('视频 $index'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      scroll.jumpTo(140);
      await tester.pumpAndSettle();
      final filters = find.byType(BackdropFilter);
      expect(
        filters,
        findsNWidgets(AdvancedMaterials.progressiveBlurBandCount),
      );
      final rects = [
        for (var i = 0; i < AdvancedMaterials.progressiveBlurBandCount; i++)
          tester.getRect(filters.at(i)),
      ];
      expect(rects.every((r) => r.top == 0), isTrue);
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].height, lessThan(rects[i - 1].height));
      }
      final decorated = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(ScrollUnderToolbar),
          matching: find.byType(DecoratedBox),
        ),
      );
      for (final box in decorated) {
        final decoration = box.decoration as BoxDecoration;
        expect(decoration.border, isNull);
      }
    },
  );

  testWidgets('MallLinkMenu in island triggers MxPopoverMenu with share and copy actions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(glass: true),
        home: Scaffold(
          body: Center(
            child: MxCapsuleIsland(
              children: [
                MallLinkMenu(
                  uri: Uri.parse('https://mall.bilibili.com/detail.html?itemsId=1'),
                  inIsland: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('分享或复制链接'));
    await tester.pumpAndSettle();

    expect(find.byType(MxPopoverMenuItem), findsNWidgets(2));
    expect(find.text('分享链接'), findsOneWidget);
    expect(find.text('复制链接'), findsOneWidget);
  });

  testWidgets('MxProgressiveAppBar enforces dark status bar icons in light theme and light icons in dark theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: buildTheme(glass: true, brightness: Brightness.light),
        home: const Scaffold(
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(kToolbarHeight),
            child: MxProgressiveAppBar(title: Text('设置')),
          ),
        ),
      ),
    );
    var appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.systemOverlayStyle, SystemUiOverlayStyle.dark);

    await tester.pumpWidget(
      MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: buildTheme(glass: true, brightness: Brightness.dark),
        home: const Scaffold(
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(kToolbarHeight),
            child: MxProgressiveAppBar(title: Text('设置')),
          ),
        ),
      ),
    );
    appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.systemOverlayStyle, SystemUiOverlayStyle.light);
  });

  testWidgets('ScrollUnderToolbar keeps progressive blur mounted without dip when extent expands while scrolled', (tester) async {
    final controller = TabController(length: 1, vsync: tester);
    addTearDown(controller.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final extentNotifier = ValueNotifier<double>(46);
    addTearDown(extentNotifier.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(glass: true),
        home: Scaffold(
          body: ValueListenableBuilder<double>(
            valueListenable: extentNotifier,
            builder: (context, extent, _) => ScrollUnderToolbar(
              extent: extent,
              controller: controller,
              underlaps: const {0},
              leadingSpaces: const {},
              toolbar: SizedBox(height: extent),
              pages: [
                ListView.builder(
                  controller: scroll,
                  itemExtent: 80,
                  itemCount: 30,
                  itemBuilder: (_, index) => Text('项目 $index'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    scroll.jumpTo(120);
    await tester.pumpAndSettle();
    expect(
      find.byType(BackdropFilter),
      findsNWidgets(AdvancedMaterials.progressiveBlurBandCount),
    );

    extentNotifier.value = 98;
    await tester.pump();
    expect(
      find.byType(BackdropFilter),
      findsNWidgets(AdvancedMaterials.progressiveBlurBandCount),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'MxPopoverMenu dismisses on tap without hitting card underneath and scrolls list seamlessly on vertical drag',
    (tester) async {
      tester.view
        ..physicalSize = const Size(400, 720)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      var cardTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(glass: true),
          home: Scaffold(
            body: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Builder(
                    builder: (context) => ElevatedButton(
                      onPressed: () => showMxPopoverMenu<int>(
                        context: context,
                        anchor: mxAnchorFromContext(context),
                        dismissOnScroll: true,
                        items: const [
                          MxMenuOption(value: 1, label: '稍后再看'),
                          MxMenuOption(value: 2, label: '不感兴趣'),
                          MxMenuOption(value: 3, label: '拉黑作者'),
                        ],
                      ),
                      child: const Text('更多操作'),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scroll,
                    itemExtent: 80,
                    itemCount: 30,
                    itemBuilder: (_, index) => InkWell(
                      onTap: () => cardTaps++,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text('视频卡片 $index'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('更多操作'));
      await tester.pumpAndSettle();
      expect(find.byType(MxPopoverMenuItem), findsNWidgets(3));

      await tester.tapAt(const Offset(120, 480));
      await tester.pumpAndSettle();
      expect(find.byType(MxPopoverMenuItem), findsNothing);
      expect(cardTaps, 0);
      expect(scroll.offset, 0);

      await tester.tap(find.text('更多操作'));
      await tester.pumpAndSettle();
      expect(find.byType(MxPopoverMenuItem), findsNWidgets(3));

      await tester.dragFrom(const Offset(120, 480), const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(find.byType(MxPopoverMenuItem), findsNothing);
      expect(cardTaps, 0);
      expect(scroll.offset, greaterThan(50));
    },
  );

  test('AppPaletteStyle restricts options to 5, defaults null/-1 to standard, and guarantees >= 4.5 contrast across all presets', () async {
    expect(AppPaletteStyle.values.length, 5);
    expect(AppPaletteStyle.values.first, AppPaletteStyle.standard);
    expect(AppPaletteStyle.standard.label, '标准');

    await GStorage.setting.delete(SettingBoxKey.schemeVariant);
    expect(Pref.paletteStyle, AppPaletteStyle.standard);
    expect(Pref.schemeVariant, FlexSchemeVariant.tonalSpot);

    await GStorage.setting.put(
      SettingBoxKey.schemeVariant,
      AppPaletteStyle.standard.storageValue,
    );
    expect(Pref.paletteStyle, AppPaletteStyle.standard);
    expect(Pref.schemeVariant, FlexSchemeVariant.tonalSpot);

    await GStorage.setting.put(
      SettingBoxKey.schemeVariant,
      FlexSchemeVariant.vivid.index,
    );
    expect(Pref.paletteStyle, AppPaletteStyle.vivid);
    expect(Pref.schemeVariant, FlexSchemeVariant.vivid);

    await GStorage.setting.put(
      SettingBoxKey.schemeVariant,
      FlexSchemeVariant.candyPop.index,
    );
    expect(Pref.paletteStyle, AppPaletteStyle.material3);
    expect(Pref.schemeVariant, FlexSchemeVariant.candyPop);

    await GStorage.setting.put(
      SettingBoxKey.schemeVariant,
      FlexSchemeVariant.material3Legacy.index,
    );
    expect(Pref.paletteStyle, AppPaletteStyle.material3);

    for (final seed in colorThemeTypes) {
      for (final brightness in Brightness.values) {
        final raw = AppPaletteStyle.standard.buildColorScheme(
          seed.color,
          brightness,
        );
        expect(
          raw.surface,
          brightness == Brightness.dark
              ? const Color(0xFF121316)
              : const Color(0xFFF7F8FA),
        );
        if (brightness == Brightness.light) {
          expect(raw.surfaceContainerLow, Colors.white);
        }
        expect(raw.surfaceTint, Colors.transparent);

        for (final scheme in [raw, SoftDynamicColors.apply(raw)]) {
          for (final (fg, bg) in [
            (scheme.onPrimary, scheme.primary),
            (scheme.onPrimaryContainer, scheme.primaryContainer),
            (scheme.onSecondary, scheme.secondary),
            (scheme.onSecondaryContainer, scheme.secondaryContainer),
            (scheme.onTertiary, scheme.tertiary),
            (scheme.onTertiaryContainer, scheme.tertiaryContainer),
            (scheme.onSurface, scheme.surface),
            (scheme.onSurfaceVariant, scheme.surface),
            (scheme.onError, scheme.error),
            (scheme.onErrorContainer, scheme.errorContainer),
          ]) {
            expect(
              _contrastRatio(fg, bg),
              greaterThanOrEqualTo(4.5),
              reason: '${seed.label}/${brightness.name}',
            );
          }
        }
      }
    }
  });

  test(
    'variable_blur.frag registers required Impeller uniforms and resolveVariableBlurRadius scales monotonically',
    () {
      final shaderFile = File('shaders/variable_blur.frag');
      expect(shaderFile.existsSync(), isTrue);
      final source = shaderFile.readAsStringSync();
      for (final token in const [
        'u_size',
        'u_top_px',
        'u_bottom_px',
        'u_max_radius',
        'u_feather_px',
        'IMPELLER_TARGET_OPENGLES',
        'smoothstep',
      ]) {
        expect(source, contains(token));
      }

      final taps = RegExp(
        r'vec3\((-?\d+\.\d+), (-?\d+\.\d+), (\d+\.\d+)\)',
      ).allMatches(source).toList();
      expect(taps, hasLength(16));
      var totalWeight = 1.0;
      for (final (index, tap) in taps.indexed) {
        final radiusSquared = (index + .5) / taps.length;
        final radius = math.sqrt(radiusSquared);
        final angle = (index + .5) * 2.39996323;
        final weight = math.exp(-2.2 * radiusSquared);
        expect(double.parse(tap[1]!), closeTo(math.cos(angle) * radius, 1e-8));
        expect(double.parse(tap[2]!), closeTo(math.sin(angle) * radius, 1e-8));
        expect(double.parse(tap[3]!), closeTo(weight, 1e-8));
        totalWeight += weight;
      }
      final divisor = RegExp(r'INV_WEIGHT = (\d+\.\d+)').firstMatch(source)!;
      expect(double.parse(divisor[1]!), closeTo(1 / totalWeight, 1e-8));

      expect(
        AdvancedMaterials.resolveVariableBlurRadius(0.0, blurRadius: 14),
        0.0,
      );
      final mid = AdvancedMaterials.resolveVariableBlurRadius(
        0.5,
        blurRadius: 14,
      );
      final full = AdvancedMaterials.resolveVariableBlurRadius(
        1.0,
        blurRadius: 14,
      );
      final doubled = AdvancedMaterials.resolveVariableBlurRadius(
        1.0,
        blurRadius: 28,
      );
      expect(mid, greaterThan(0.0));
      expect(full, greaterThan(mid));
      expect(doubled, closeTo(full * 2, 1e-6));
    },
  );

  testWidgets(
    'MxContinuousBlurStack rasterizes monotonically from strong top blur to crisp bottom edge without darkening',
    (tester) async {
      tester.view
        ..physicalSize = const Size(240, 200)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: boundaryKey,
              child: SizedBox(
                width: 200,
                height: 160,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(painter: _VerticalStripePainter()),
                    const MxContinuousBlurStack(
                      progress: 1.0,
                      blurRadius: 18,
                      overlay: SizedBox.expand(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final byteData = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.0);
        try {
          return await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        } finally {
          image.dispose();
        }
      });
      expect(byteData, isNotNull);
      final pixels = byteData!.buffer.asUint8List();

      (int minLuma, int maxLuma, int amplitude) rowStats(int y) {
        var minV = 255;
        var maxV = 0;
        for (var x = 24; x < 176; x++) {
          final offset = (y * 200 + x) * 4;
          final r = pixels[offset];
          final g = pixels[offset + 1];
          final b = pixels[offset + 2];
          final luma = ((r + g + b) / 3).round();
          if (luma < minV) minV = luma;
          if (luma > maxV) maxV = luma;
        }
        return (minV, maxV, maxV - minV);
      }

      final top = rowStats(10);
      final upperMid = rowStats(64);
      final lowerMid = rowStats(116);
      final bottom = rowStats(158);

      // Top edge should be strongly blurred (greatly reduced amplitude vs crisp stripes).
      expect(top.$3, lessThan(180));
      // Bottom edge should preserve raw black/white stripe contrast with zero darkening/haze.
      expect(bottom.$1, lessThanOrEqualTo(15));
      expect(bottom.$2, greaterThanOrEqualTo(240));
      expect(bottom.$3, greaterThanOrEqualTo(225));
      // Contrast recovers monotonically from top to bottom.
      expect(upperMid.$3, greaterThanOrEqualTo(top.$3));
      expect(lowerMid.$3, greaterThanOrEqualTo(upperMid.$3));
      expect(bottom.$3, greaterThan(lowerMid.$3));
    },
  );

  test(
    'MxProgressiveBlurBackdrop.buildTopScrimDecorations darkens top edge cleanly, fades to transparent bottom, and keeps >= 7.0 contrast',
    () {
      for (final brightness in Brightness.values) {
        final surface = brightness == Brightness.dark
            ? const Color(0xFF121316)
            : const Color(0xFFF7F8FA);
        for (final wallpaper in [false, true]) {
          for (final glass in [true, false]) {
            final result = MxProgressiveBlurBackdrop.buildTopScrimDecorations(
              surface: surface,
              brightness: brightness,
              progress: 1.0,
              glass: glass,
              wallpaper: wallpaper,
            );
            final baseGrad = result.base.gradient! as LinearGradient;
            final scrimGrad = result.scrim.gradient! as LinearGradient;

            expect(baseGrad.colors.last.a, 0.0);
            expect(scrimGrad.colors.last.a, 0.0);
            expect(scrimGrad.colors.first.a, greaterThan(0.0));
            for (var i = 1; i < baseGrad.colors.length; i++) {
              expect(
                baseGrad.colors[i].a,
                lessThanOrEqualTo(baseGrad.colors[i - 1].a),
              );
            }
            for (var i = 1; i < scrimGrad.colors.length; i++) {
              expect(
                scrimGrad.colors[i].a,
                lessThanOrEqualTo(scrimGrad.colors[i - 1].a),
              );
            }

            if (brightness == Brightness.light && glass) {
              final composited = Color.alphaBlend(
                scrimGrad.colors.first,
                Color.alphaBlend(baseGrad.colors.first, Colors.white),
              );
              expect(composited.computeLuminance(), lessThan(0.72));
              expect(
                _contrastRatio(Colors.black, composited),
                greaterThanOrEqualTo(7.0),
              );
            }
          }
        }
      }
    },
  );
}

class _VerticalStripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const stripeWidth = 12.0;
    final white = Paint()..color = const Color(0xFFFFFFFF);
    final black = Paint()..color = const Color(0xFF000000);
    for (var x = 0.0, index = 0; x < size.width; x += stripeWidth, index++) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, stripeWidth, size.height),
        index.isEven ? white : black,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
