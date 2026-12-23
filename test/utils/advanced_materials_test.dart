import 'dart:io';
import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/custom_toast.dart';
import 'package:PiliPlus/common/widgets/floating_navigation_bar.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/common/widgets/scaffold/bottom_sheet.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/common/widgets/sliver/sliver_floating_header.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show BackdropFilterLayer;
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart' hide NavigationIndicator;

double contrast(Color a, Color b) =>
    (math.max(a.computeLuminance(), b.computeLuminance()) + .05) /
    (math.min(a.computeLuminance(), b.computeLuminance()) + .05);

ThemeData testTheme(Brightness brightness) => ThemeUtils.getThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: Colors.blue,
    brightness: brightness,
  ),
  isDynamic: false,
  isDark: brightness == Brightness.dark,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('piliplus-materials-');
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('setting');
  });
  setUp(() => GStorage.setting.clear());
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('opacity offset is unchanged at each brightness default', () {
    for (final brightness in Brightness.values) {
      final base = AdvancedMaterials.defaultOpacityFor(brightness);
      expect(
        AdvancedMaterials.resolveOpacity(
          .12,
          brightness: brightness,
          setting: base,
        ),
        closeTo(base + .12, .00001),
      );
    }
  });

  testWidgets('a protected toolbar keeps contrast over chat history at rest', (
    tester,
  ) async {
    final progress = ValueNotifier(0.0);
    addTearDown(progress.dispose);
    await tester.runAsync(
      () => GStorage.setting.put(SettingBoxKey.advancedMaterials, true),
    );
    for (final brightness in Brightness.values) {
      final theme = testTheme(brightness);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(brightness),
          theme: theme,
          home: Center(
            child: SizedBox(
              width: 320,
              height: 112,
              child: MxProgressiveBlurBackdrop(
                progressListenable: progress,
                forceVisible: true,
              ),
            ),
          ),
        ),
      );
      final stack = tester.widget<MxContinuousBlurStack>(
        find.byType(MxContinuousBlurStack),
      );
      final gradient =
          ((stack.overlay as DecoratedBox).decoration as BoxDecoration)
                  .gradient!
              as LinearGradient;
      expect(gradient.stops, [0, .75, 1]);
      expect(gradient.colors.last.a, 0);
      for (final background in [Colors.white, Colors.black]) {
        expect(
          contrast(
            theme.colorScheme.onSurface,
            Color.alphaBlend(gradient.colors[1], background),
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  test('G2 corners stay inside their bounds and Sheet only rounds the top', () {
    const rect = Rect.fromLTWH(0, 0, 200, 100);
    final dialog = const G2ShapeBorder(radius: 24).getOuterPath(rect);
    final sheet = const G2ShapeBorder(
      radius: 32,
      topOnly: true,
    ).getOuterPath(rect);
    expect(dialog.getBounds(), rect);
    expect(dialog.contains(const Offset(1, 1)), isFalse);
    expect(dialog.contains(const Offset(1, 99)), isFalse);
    expect(sheet.contains(const Offset(1, 99)), isTrue);
    expect(sheet.contains(const Offset(1, 1)), isFalse);
  });

  test('tab theme shares the home underline in light and dark mode', () {
    for (final brightness in Brightness.values) {
      final theme = testTheme(brightness);
      final tabs = theme.tabBarTheme;
      final indicator = tabs.indicator as UnderlineTabIndicator;
      expect(tabs.indicatorSize, TabBarIndicatorSize.label);
      expect(
        indicator.borderSide,
        BorderSide(color: theme.colorScheme.primary, width: 3),
      );
      expect(
        indicator.borderRadius,
        const BorderRadius.all(Radius.circular(3)),
      );
      expect(indicator.insets, const EdgeInsets.symmetric(horizontal: 3));
    }
  });

  testWidgets('opaque sheets skip backdrop blur with glass enabled', (
    tester,
  ) async {
    await tester.runAsync(
      () => GStorage.setting.put(SettingBoxKey.advancedMaterials, true),
    );
    final animation = AnimationController(vsync: tester, value: 1);
    addTearDown(animation.dispose);

    Widget app({
      required bool opaqueContent,
      Brightness brightness = Brightness.light,
    }) => MaterialApp(
      theme: testTheme(brightness),
      home: Scaffold(
        body: BottomSheet_(
          animationController: animation,
          opaqueContent: opaqueContent,
          onClosing: () {},
          builder: (_) => const SizedBox(height: 300),
        ),
      ),
    );

    await tester.pumpWidget(app(opaqueContent: false));
    expect(find.byType(BackdropFilter), findsOneWidget);
    await tester.pumpWidget(app(opaqueContent: true));
    expect(find.byType(BackdropFilter), findsNothing);
    final surface = tester.widget<Material>(
      find.descendant(
        of: find.byType(BottomSheet_),
        matching: find.byType(Material),
      ),
    );
    expect(surface.clipBehavior, Clip.antiAlias);

    await tester.pumpWidget(
      app(opaqueContent: false, brightness: Brightness.dark),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsOneWidget);
    final darkSurface = tester.widget<Material>(
      find.descendant(
        of: find.byType(BottomSheet_),
        matching: find.byType(Material),
      ),
    );
    expect(darkSurface.color!.a, greaterThanOrEqualTo(.67));
  });

  testWidgets('floating filter only blurs when it actually overlaps the list', (
    tester,
  ) async {
    await tester.runAsync(
      () => GStorage.setting.put(SettingBoxKey.advancedMaterials, true),
    );
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: testTheme(Brightness.light),
        home: Scaffold(
          body: CustomScrollView(
            controller: scroll,
            slivers: [
              SliverFloatingHeaderWidget(
                glassOnOverlap: true,
                backgroundColor: Colors.white,
                child: SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () => taps++,
                    child: const Text('筛选'),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: 40,
                itemBuilder: (_, i) =>
                    SizedBox(height: 70, child: Text('结果 $i')),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.layers.whereType<BackdropFilterLayer>(), isEmpty);
    scroll.jumpTo(300);
    await tester.pumpAndSettle();
    expect(tester.layers.whereType<BackdropFilterLayer>(), isEmpty);
    final drag =
        scroll.position.drag(
          DragStartDetails(globalPosition: const Offset(200, 300)),
          () {},
        )..update(
          DragUpdateDetails(
            globalPosition: const Offset(200, 420),
            delta: const Offset(0, 120),
            primaryDelta: 120,
          ),
        );
    await tester.pump();
    expect(tester.layers.whereType<BackdropFilterLayer>(), hasLength(1));
    drag.end(DragEndDetails(primaryVelocity: 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('筛选'));
    expect(taps, 1);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.layers.whereType<BackdropFilterLayer>(), isEmpty);
  });

  for (final (readableBackdrop, brightness) in [
    (false, Brightness.dark),
    (true, Brightness.dark),
    (true, Brightness.light),
  ]) {
    testWidgets(
      'list passes under the toolbar without moving its filter target '
      '(readable backdrop: $readableBackdrop, $brightness)',
      (
        tester,
      ) async {
        await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.advancedMaterials, true),
        );
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        var filterTaps = 0;
        var toolbarTaps = 0;
        Widget app() => MaterialApp(
          theme: testTheme(brightness),
          home: Scaffold(
            body: DefaultTabController(
              length: 1,
              child: Builder(
                builder: (context) => ScrollUnderToolbar(
                  readableBackdrop: readableBackdrop,
                  extent: 96,
                  controller: DefaultTabController.of(context),
                  underlaps: const {0},
                  leadingSpaces: const {},
                  toolbar: Align(
                    alignment: Alignment.topCenter,
                    child: TextButton(
                      onPressed: () => toolbarTaps++,
                      child: const Text('顶栏'),
                    ),
                  ),
                  pages: [
                    CustomScrollView(
                      controller: scroll,
                      slivers: [
                        SliverFloatingHeaderWidget(
                          glassOnOverlap: true,
                          backgroundColor: ColorScheme.of(context).surface,
                          child: SizedBox(
                            height: 44,
                            child: TextButton(
                              onPressed: () => filterTaps++,
                              child: const Text('筛选'),
                            ),
                          ),
                        ),
                        SliverFixedExtentList.builder(
                          itemExtent: 70,
                          itemCount: 40,
                          itemBuilder: (_, i) => Text('结果 $i'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pumpWidget(app());
        final maxExtent = scroll.position.maxScrollExtent;
        expect(tester.getTopLeft(find.text('结果 0')).dy, 140);
        expect(find.byType(BackdropFilter), findsNothing);

        scroll.jumpTo(20);
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
        scroll.jumpTo(300);
        await tester.pumpAndSettle();
        final blurCount = readableBackdrop
            ? 1
            : AdvancedMaterials.progressiveBlurBandCount;
        expect(
          find.byType(BackdropFilter),
          findsNWidgets(blurCount),
        );
        final detachedHeight = tester
            .getSize(find.byType(BackdropFilter).first)
            .height;
        final drag =
            scroll.position.drag(
              DragStartDetails(globalPosition: const Offset(200, 300)),
              () {},
            )..update(
              DragUpdateDetails(
                globalPosition: const Offset(200, 420),
                delta: const Offset(0, 120),
                primaryDelta: 120,
              ),
            );
        await tester.pump();
        expect(
          find.byType(BackdropFilter),
          findsNWidgets(blurCount),
        );
        drag.end(DragEndDetails(primaryVelocity: 0));
        await tester.pumpAndSettle();
        final hasFilterFeather =
            readableBackdrop && brightness == Brightness.light;
        expect(
          find.byType(BackdropFilter),
          findsNWidgets(blurCount + (hasFilterFeather ? 1 : 0)),
        );
        if (readableBackdrop) {
          expect(detachedHeight, 124);
          expect(tester.getSize(find.byType(BackdropFilter).first).height, 96);
          expect(
            tester.layers.whereType<BackdropFilterLayer>(),
            hasLength(hasFilterFeather ? 3 : 2),
          );
        }
        if (hasFilterFeather) {
          final feather = find.byType(BackdropFilter).last;
          expect(tester.getTopLeft(feather).dy, 140);
          expect(tester.getSize(feather).height, 28);
        }
        expect(tester.getTopLeft(find.text('筛选')).dy, greaterThan(96));
        await tester.tap(find.text('筛选'));
        await tester.tap(find.text('顶栏'));
        expect((filterTaps, toolbarTaps), (1, 1));

        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
        await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.advancedMaterials, false),
        );
        await tester.pumpWidget(app());
        expect(tester.getTopLeft(find.text('结果 0')).dy, 140);
        expect(scroll.position.maxScrollExtent, maxExtent);
      },
    );
  }

  testWidgets(
    'home channels retain one blur layer while tint follows and reverses the slide',
    (tester) async {
      await tester.runAsync(
        () => GStorage.setting.putAll({
          SettingBoxKey.advancedMaterials: true,
          'materialQuality': 2, // Power-saving preset from an earlier APK.
          'materialPerformance': 2,
        }),
      );
      final tabs = TabController(length: 3, vsync: tester);
      final scroll = ScrollController();
      addTearDown(tabs.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(Brightness.light),
          home: Scaffold(
            body: ScrollUnderToolbar(
              extent: 96,
              controller: tabs,
              underlaps: const {0, 2},
              leadingSpaces: const {},
              keepBackdropAtTop: true,
              toolbar: const SizedBox.expand(),
              pages: [
                ListView.builder(
                  key: const PageStorageKey('scrolled channel'),
                  controller: scroll,
                  itemExtent: 80,
                  itemCount: 30,
                  itemBuilder: (_, index) => Text('条目 $index'),
                ),
                const Align(
                  alignment: Alignment.topLeft,
                  child: Text('分区首行'),
                ),
                const SizedBox.expand(),
              ],
            ),
          ),
        ),
      );
      final blur = find.byType(MxContinuousBlurStack);
      final layer = tester.element(blur);
      double tint() {
        final widget = tester.widget<MxContinuousBlurStack>(blur);
        expect(tester.element(blur), same(layer));
        expect(widget.progress, 1);
        expect(find.byType(BackdropFilter), findsOneWidget);
        final decoration =
            (widget.overlay as DecoratedBox).decoration as BoxDecoration;
        return (decoration.gradient! as LinearGradient).colors.first.a;
      }

      final atTop = tint();
      expect(tester.getSize(blur).height, 96);
      scroll.jumpTo(120);
      await tester.pump();
      final scrolled = tint();
      expect(scrolled, greaterThan(atTop));
      expect(tester.getSize(blur).height, 96 + 34);

      tabs.animateTo(2);
      await tester.pump();
      expect(tint(), scrolled);
      await tester.pump(const Duration(milliseconds: 150));
      final midway = tint();
      expect(midway, allOf(lessThan(scrolled), greaterThan(atTop)));
      expect(
        tester.getSize(blur).height,
        allOf(greaterThan(96), lessThan(96 + 34)),
      );
      tabs.animateTo(0);
      await tester.pump();
      expect(tint(), closeTo(midway, .001));
      await tester.pumpAndSettle();
      expect(tint(), scrolled);

      tabs.animateTo(2);
      await tester.pumpAndSettle();
      expect(tint(), atTop);
      expect(tester.getSize(blur).height, 96);
      tabs.animateTo(1);
      await tester.pumpAndSettle();
      expect(tint(), atTop);
      expect(
        tester.getBottomLeft(blur).dy,
        tester.getTopLeft(find.text('分区首行')).dy,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shared dialogs, input, menus and sheets use one clipped backdrop',
    (tester) async {
      await tester.runAsync(
        () => GStorage.setting.putAll({
          SettingBoxKey.advancedMaterials: true,
          'materialQuality': 2,
          'materialPerformance': 2,
        }),
      );
      late BuildContext host;
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(Brightness.light),
          home: Builder(
            builder: (context) {
              host = context;
              return const Scaffold(body: Text('背景内容'));
            },
          ),
        ),
      );
      final dialogResult = showDialog<bool>(
        context: host,
        builder: (context) => AlertDialog(
          title: const Text('确认操作'),
          content: const TextField(),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsOneWidget);
      final filter = find.byType(BackdropFilter);
      final clip = find
          .ancestor(of: filter, matching: find.byType(PhysicalShape))
          .first;
      expect(tester.widget<PhysicalShape>(clip).clipBehavior, Clip.antiAlias);
      expect(
        find.descendant(of: clip, matching: find.byType(ClipPath)),
        findsNothing,
      );
      await tester.enterText(find.byType(TextField), '输入内容');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getBottomRight(find.text('确认')).dy, lessThan(600));
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(await dialogResult, isTrue);
      tester.view.resetViewInsets();
      final menuResult = showMenu<int>(
        context: host,
        position: const RelativeRect.fromLTRB(200, 50, 0, 0),
        items: const [PopupMenuItem(value: 1, child: Text('菜单项'))],
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.tap(find.text('菜单项'));
      await tester.pumpAndSettle();
      expect(await menuResult, 1);
      final sheetResult = showModalBottomSheet<int>(
        context: host,
        builder: (context) => TextButton(
          onPressed: () => Navigator.pop(context, 2),
          child: const Text('关闭面板'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.tap(find.text('关闭面板'));
      await tester.pumpAndSettle();
      expect(await sheetResult, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('floating bar retains size, outline, labels and selection', (
    tester,
  ) async {
    Size? baseline;
    for (final enabled in [false, true]) {
      await tester.runAsync(
        () => GStorage.setting.put(SettingBoxKey.advancedMaterials, enabled),
      );
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(Brightness.light),
          home: Scaffold(
            body: Center(
              child: FloatingNavigationBar(
                destinations: const [
                  FloatingNavigationDestination(
                    icon: Icon(Icons.home),
                    label: '首页',
                  ),
                  FloatingNavigationDestination(
                    icon: Icon(Icons.dynamic_feed),
                    label: '动态',
                  ),
                  FloatingNavigationDestination(
                    icon: Icon(Icons.shopping_bag),
                    label: '会员购',
                  ),
                  FloatingNavigationDestination(
                    icon: Icon(Icons.person),
                    label: '我的',
                  ),
                ],
                onDestinationSelected: (value) => selected = value,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final surface = find.byType(SurfaceMaterial);
      final size = tester.getSize(surface);
      baseline ??= size;
      expect(size, baseline);
      expect(size, const Size(344, 64));
      expect(
        tester.widget<SurfaceMaterial>(surface).material.shape,
        isA<RoundedSuperellipseBorder>(),
      );
      expect(
        find.byType(BackdropFilter),
        enabled ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('会员购'));
      expect(selected, 2);
    }
  });

  testWidgets(
    'foreground text and actions retain contrast over themed and extreme backdrops',
    (tester) async {
      await tester.runAsync(
        () => GStorage.setting.put(SettingBoxKey.advancedMaterials, true),
      );
      Future<void> verifyDialogContrast({
        required List<Brightness> modes,
        required bool extremeBackdrops,
      }) async {
        for (final brightness in modes) {
          final theme = testTheme(brightness);
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('${brightness.name}-$extremeBackdrops'),
              theme: theme,
              home: Scaffold(
                body: SurfaceMaterial(
                  kind: SurfaceMaterialKind.dialog,
                  material: Material(
                    shape: theme.dialogTheme.shape,
                    color: theme.colorScheme.surface,
                    child: const SizedBox(
                      width: 200,
                      height: 100,
                      child: Text('清晰文字'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final foregroundMaterial = tester.widget<Material>(
            find
                .descendant(
                  of: find.byType(BackdropFilter),
                  matching: find.byType(Material),
                )
                .first,
          );
          final tint = foregroundMaterial.color!;
          final backgrounds = extremeBackdrops
              ? const [Colors.black, Colors.white]
              : [
                  theme.colorScheme.surface,
                  brightness == Brightness.dark ? Colors.black : Colors.white,
                ];
          for (final background in backgrounds) {
            final composite = Color.alphaBlend(tint, background);
            for (final text in [
              theme.colorScheme.onSurface,
              theme.colorScheme.primary,
              theme.colorScheme.error,
            ]) {
              expect(contrast(text, composite), greaterThanOrEqualTo(4.5));
            }
          }
        }
      }

      // Default 50% light / 55% dark retains >= 4.5 contrast on realistic themed backdrops.
      await verifyDialogContrast(
        modes: Brightness.values,
        extremeBackdrops: false,
      );

      // High-opacity user setting (90%) retains >= 4.5 even over inverted extreme backdrops.
      await tester.runAsync(
        () => GStorage.setting.putAll({
          SettingBoxKey.advancedMaterialLightOpacity: 0.90,
          SettingBoxKey.advancedMaterialDarkOpacity: 0.90,
        }),
      );
      await verifyDialogContrast(
        modes: Brightness.values,
        extremeBackdrops: true,
      );
    },
  );

  testWidgets(
    'explicit black player menus retain white-label contrast in light pages',
    (tester) async {
      for (final enabled in [false, true]) {
        await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.advancedMaterials, enabled),
        );
        ThemeUtils.darkTheme = testTheme(Brightness.dark);
        final light = testTheme(Brightness.light);
        late BuildContext host;
        await tester.pumpWidget(
          MaterialApp(
            theme: light,
            home: Builder(
              builder: (context) {
                host = context;
                return const Scaffold(body: SizedBox());
              },
            ),
          ),
        );
        for (final menuColor in [
          Colors.black.withValues(alpha: .8),
          WeekoStyle.darkOverlayColor,
        ]) {
          final result = showMenu<void>(
            context: host,
            color: menuColor,
            position: const RelativeRect.fromLTRB(100, 100, 0, 0),
            items: const [
              PopupMenuItem(
                child: Text('1.0X', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
          await tester.pumpAndSettle();
          final material = tester.widget<Material>(
            find
                .descendant(
                  of: find.byType(SurfaceMaterial),
                  matching: find.byType(Material),
                )
                .last,
          );
          expect(
            contrast(
              Colors.white,
              Color.alphaBlend(material.color!, Colors.white),
            ),
            greaterThanOrEqualTo(4.5),
          );
          if (!enabled) expect(material.color!.a, 1);
          Navigator.of(host).pop();
          await tester.pumpAndSettle();
          await result;
        }
      }
    },
  );

  testWidgets('disabled setting uses opaque theme material and no filter', (
    tester,
  ) async {
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        theme: testTheme(Brightness.light),
        home: Builder(
          builder: (context) {
            host = context;
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );
    showDialog<void>(
      context: host,
      builder: (_) => const AlertDialog(title: Text('不透明对话框')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    final surface = tester.widget<SurfaceMaterial>(
      find.byType(SurfaceMaterial),
    );
    expect(surface.material.color!.a, 1);
  });

  testWidgets(
    'toast, loading, and warning overlays use blurred glass when enabled',
    (tester) async {
      for (final enabled in [false, true]) {
        await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.advancedMaterials, enabled),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: testTheme(Brightness.light),
            home: Scaffold(
              key: ValueKey(enabled),
              body: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomToast('已加入稍后再看'),
                  LoadingWidget('正在处理'),
                  NotifyWarning('请先登录'),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.byType(BackdropFilter),
          enabled ? findsNWidgets(3) : findsNothing,
        );
        expect(find.text('已加入稍后再看'), findsOneWidget);
        expect(find.text('正在处理'), findsOneWidget);
        expect(find.text('请先登录'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'WeekoCard uses translucent frost inside glass surfaces and opaque fill standalone',
    (tester) async {
      await tester.runAsync(
        () => GStorage.setting.put(SettingBoxKey.advancedMaterials, true),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(Brightness.light),
          home: const Scaffold(
            body: Column(
              children: [
                WeekoCard(child: Text('独立卡片')),
                WeekoSheetSurface(
                  expand: false,
                  child: WeekoCard(child: Text('浮层内卡片')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final standaloneMat = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('独立卡片'),
              matching: find.byType(Material),
            )
            .first,
      );
      final glassMat = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('浮层内卡片'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(standaloneMat.color!.a, 1);
      expect((standaloneMat.shape! as G2ShapeBorder).side, BorderSide.none);
      expect(glassMat.color!.a, lessThan(1));
      expect(
        (glassMat.shape! as G2ShapeBorder).side,
        isNot(BorderSide.none),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'advancedMaterialOpacity uses Light 50% / Dark 55% defaults and adjusts layered surfaces independently',
    (tester) async {
      expect(AdvancedMaterials.defaultLightOpacity, 0.50);
      expect(AdvancedMaterials.defaultDarkOpacity, 0.55);
      expect(
        AdvancedMaterials.resolveOpacity(
          0.0,
          brightness: Brightness.light,
          setting: 0.50,
        ),
        closeTo(0.50, .001),
      );
      expect(
        AdvancedMaterials.resolveOpacity(
          0.0,
          brightness: Brightness.dark,
          setting: 0.55,
        ),
        closeTo(0.55, .001),
      );
      expect(
        AdvancedMaterials.resolveOpacity(
          0.0,
          brightness: Brightness.light,
          setting: 0.20,
        ),
        lessThan(
          AdvancedMaterials.resolveOpacity(
            0.0,
            brightness: Brightness.light,
            setting: 0.50,
          ),
        ),
      );
      expect(
        AdvancedMaterials.resolveOpacity(
          0.04,
          brightness: Brightness.light,
          setting: 1.00,
        ),
        1.0,
      );

      expect(
        AdvancedMaterials.toolbarOpacity(Brightness.light),
        closeTo(.52, .001),
      );
      expect(
        AdvancedMaterials.toolbarOpacity(Brightness.dark),
        closeTo(.57, .001),
      );

      await tester.runAsync(
        () => GStorage.setting.putAll({
          SettingBoxKey.advancedMaterials: true,
          SettingBoxKey.advancedMaterialLightOpacity: 0.30,
          SettingBoxKey.advancedMaterialDarkOpacity: 0.75,
        }),
      );
      expect(
        AdvancedMaterials.toolbarOpacity(Brightness.light),
        lessThan(.52),
      );
      expect(
        AdvancedMaterials.toolbarOpacity(Brightness.dark),
        greaterThan(.70),
      );
      expect(
        AdvancedMaterials.innerCardOpacity(Brightness.light),
        lessThan(.36),
      );
      expect(
        AdvancedMaterials.innerCardOpacity(Brightness.dark),
        greaterThan(.075),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(Brightness.light),
          home: const Scaffold(
            body: Column(
              children: [
                CustomToast('半透明提示'),
                WeekoSheetSurface(
                  expand: false,
                  child: WeekoCard(child: Text('通透内卡片')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final sheetMat = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(WeekoSheetSurface),
              matching: find.byType(Material),
            )
            .first,
      );
      final innerCardMat = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('通透内卡片'),
              matching: find.byType(Material),
            )
            .first,
      );
      final toastMat = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(CustomToast),
              matching: find.byType(Material),
            )
            .first,
      );

      expect(sheetMat.color!.a, lessThan(.45));
      expect(innerCardMat.color!.a, lessThan(.30));
      expect(toastMat.color!.a, lessThan(.45 * CustomToast.toastOpacity));

      await tester.runAsync(
        () => GStorage.setting.put(
          SettingBoxKey.advancedMaterialLightOpacity,
          1.00,
        ),
      );
      expect(AdvancedMaterials.toolbarOpacity(Brightness.light), 1.0);
      expect(
        AdvancedMaterials.resolveOpacity(0.04, brightness: Brightness.light),
        1.0,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'advancedMaterialBlur caches filters at default 14 and updates dynamically across 0..30',
    (tester) async {
      expect(AdvancedMaterials.defaultBlur, 14.0);
      final defaultOverlay = AdvancedMaterials.overlayBlur;
      final defaultFloating = AdvancedMaterials.floatingBarBlur;
      final defaultAppBar = AdvancedMaterials.blurAt(1.0);

      expect(identical(AdvancedMaterials.overlayBlur, defaultOverlay), isTrue);
      expect(
        identical(AdvancedMaterials.floatingBarBlur, defaultFloating),
        isTrue,
      );
      expect(identical(AdvancedMaterials.blurAt(1.0), defaultAppBar), isTrue);

      await tester.runAsync(
        () => GStorage.setting.putAll({
          SettingBoxKey.advancedMaterials: true,
          SettingBoxKey.advancedMaterialBlur: 6.0,
        }),
      );
      final lightOverlay = AdvancedMaterials.overlayBlur;
      final lightFloating = AdvancedMaterials.floatingBarBlur;
      final lightAppBar = AdvancedMaterials.blurAt(1.0);
      expect(identical(lightOverlay, defaultOverlay), isFalse);
      expect(identical(lightFloating, defaultFloating), isFalse);
      expect(identical(lightAppBar, defaultAppBar), isFalse);
      expect(identical(AdvancedMaterials.overlayBlur, lightOverlay), isTrue);

      for (final blur in [0.0, 24.0]) {
        await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.advancedMaterialBlur, blur),
        );
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(blur),
            theme: testTheme(Brightness.light),
            home: Scaffold(
              body: Center(
                child: FloatingNavigationBar(
                  destinations: const [
                    FloatingNavigationDestination(
                      icon: Icon(Icons.home),
                      label: '首页',
                    ),
                    FloatingNavigationDestination(
                      icon: Icon(Icons.dynamic_feed),
                      label: '动态',
                    ),
                  ],
                  onDestinationSelected: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'FloatingNavigationBar uses crystalline indicator and acrylic CustomPaint when glass is enabled',
    (tester) async {
      for (final enabled in [false, true]) {
        await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.advancedMaterials, enabled),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: testTheme(Brightness.light),
            home: Scaffold(
              body: Center(
                child: FloatingNavigationBar(
                  destinations: const [
                    FloatingNavigationDestination(
                      icon: Icon(Icons.home),
                      label: '首页',
                    ),
                    FloatingNavigationDestination(
                      icon: Icon(Icons.dynamic_feed),
                      label: '动态',
                    ),
                  ],
                  onDestinationSelected: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final indicatorDec =
            tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: find.byType(NavigationIndicator),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as ShapeDecoration;
        final indicatorShape = indicatorDec.shape as RoundedSuperellipseBorder;
        if (enabled) {
          expect(indicatorDec.color!.computeLuminance(), greaterThan(.7));
          expect(indicatorShape.side, isNot(BorderSide.none));
          expect(
            find.descendant(
              of: find.byType(SurfaceMaterial),
              matching: find.byType(CustomPaint),
            ),
            findsWidgets,
          );
        } else {
          expect(indicatorShape.side, BorderSide.none);
        }
        expect(tester.takeException(), isNull);
      }
    },
  );
}
