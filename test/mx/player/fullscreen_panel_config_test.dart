import 'dart:typed_data';

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/player/fullscreen_panel.dart';
import 'package:PiliPlus/mx/player/fullscreen_panel_config.dart';
import 'package:PiliPlus/mx/player/fullscreen_top_bar.dart';
import 'package:PiliPlus/mx/storage/settings_snapshot.dart';
import 'package:PiliPlus/plugin/pl_player/models/bottom_control_type.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    GStorage.setting = await Hive.openBox('fullscreen', bytes: Uint8List(0));
  });
  setUp(() => GStorage.setting.clear());
  tearDownAll(Hive.close);

  test(
    'saved defaults and reset use the same visibility and platform choices',
    () {
      expect(FullscreenPanelConfig.bottom.isVisible(.superResolution), isFalse);
      expect(FullscreenPanelConfig.bottom.isVisible(.aiTranslate), isFalse);
      expect(FullscreenPanelConfig.quick.isVisible(.background), isFalse);
      expect(
        FullscreenQuickAction.rotateLeft.supported(desktop: false),
        isFalse,
      );
      expect(
        FullscreenQuickAction.rotateRight.supported(desktop: true),
        isTrue,
      );
      expect(
        FullscreenQuickAction.background.supported(desktop: true),
        isFalse,
      );
      expect(
        FullscreenQuickAction.background.supported(desktop: false),
        isTrue,
      );
    },
  );

  test('invalid entries fall back and future controls receive defaults', () {
    final config = FullscreenPanelConfig.decode(fullscreenRightControls, {
      'unknown': true,
      'speed': 'false',
      'qa': false,
      'sendDanmaku': false,
    });
    expect(config.order(fullscreenRightControls).first, BottomControlType.qa);
    expect(
      config.visible(fullscreenRightControls),
      contains(BottomControlType.speed),
    );
    expect(
      config.visible(fullscreenRightControls),
      isNot(contains(BottomControlType.sendDanmaku)),
    );
    final oldVersion = FullscreenPanelConfig.decode(
      fullscreenRightControls,
      42,
    );
    expect(
      oldVersion.visible(fullscreenRightControls),
      fullscreenRightControls,
    );
  });

  test(
    'bottom and quick orders persist independently including hidden entries',
    () async {
      final bottom = FullscreenPanelConfig.bottom
        ..swap(.sendDanmaku, .dmChart)
        ..setVisible(.qa, false);
      await GStorage.putSetting(
        SettingBoxKey.fullscreenBottomControls,
        bottom.encode(),
      );
      final quick = FullscreenPanelConfig.quick
        ..swap(.flipX, .flipY)
        ..setVisible(.listen, false);
      await GStorage.putSetting(
        SettingBoxKey.fullscreenQuickActions,
        quick.encode(),
      );

      final restored = FullscreenPanelConfig.bottom;
      expect(
        restored.order(fullscreenRightControls).first,
        BottomControlType.dmChart,
      );
      expect(restored.isVisible(.qa), isFalse);
      final restoredQuick = FullscreenPanelConfig.quick;
      expect(restoredQuick.order([.flipX, .flipY]), [
        FullscreenQuickAction.flipY,
        FullscreenQuickAction.flipX,
      ]);
      expect(restoredQuick.isVisible(.listen), isFalse);
    },
  );

  testWidgets('send text remains clickable with a transparent background', (
    tester,
  ) async {
    var taps = 0;
    final theme = ThemeData.dark();
    Future<void> show(bool available, {bool materials = false}) =>
        tester.pumpWidget(
          MaterialApp(
            theme: theme.copyWith(
              extensions: [
                AdvancedMaterials.theme(theme.colorScheme, enabled: materials),
              ],
            ),
            home: Scaffold(
              body: FullscreenSendDanmaku(
                available: available,
                onTap: () => taps++,
              ),
            ),
          ),
        );
    await show(true);
    await tester.tap(find.text('发弹幕'));
    expect(taps, 1);
    expect(find.byType(BackdropFilter), findsNothing);
    await show(true, materials: true);
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    final button = tester.widget<TextButton>(find.byType(TextButton));
    expect(button.style!.backgroundColor!.resolve({}), Colors.transparent);
    await show(false);
    expect(find.text('发弹幕'), findsNothing);
  });

  testWidgets(
    'player editor follows the app theme and uses one glass surface',
    (
      tester,
    ) async {
      final mode = ValueNotifier(ThemeMode.light);
      addTearDown(mode.dispose);
      ThemeData theme(Brightness brightness) {
        final scheme = ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: brightness,
        );
        return ThemeData(colorScheme: scheme).copyWith(
          extensions: [AdvancedMaterials.theme(scheme, enabled: true)],
        );
      }

      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: mode,
          builder: (_, value, _) => GetMaterialApp(
            theme: theme(.light),
            darkTheme: theme(.dark),
            themeMode: value,
            home: Theme(
              data: theme(.dark),
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showFullscreenPanel(context, inPlayer: true),
                  child: const Text('打开编辑器'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开编辑器'));
      await tester.pumpAndSettle();
      final editor = find.byType(FullscreenPanelEditor);
      expect(Theme.of(tester.element(editor)).brightness, Brightness.light);
      expect(find.byType(BackdropFilter), findsOneWidget);
      mode.value = ThemeMode.dark;
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(editor)).brightness, Brightness.dark);
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(editor, findsNothing);
    },
  );

  testWidgets('isolated menu content respects the glass preference', (
    tester,
  ) async {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.green);
    for (final enabled in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme).copyWith(
            extensions: [AdvancedMaterials.theme(scheme, enabled: enabled)],
          ),
          home: const WeekoSheetSurface(
            isolateContentRepaint: true,
            child: WeekoCard(key: ValueKey('menu'), child: Text('视频操作')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(BackdropFilter),
        enabled ? findsOneWidget : findsNothing,
      );
      final card = tester.element(find.byKey(const ValueKey('menu')));
      expect(
        card.findAncestorWidgetOfExactType<RepaintBoundary>()?.child,
        card.widget,
      );
      expect(WeekoStyle.inGlassSurface(card), enabled);
    }
  });

  testWidgets('editor previews drag and tap placement, then cancels or saves', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFullscreenPanel(context),
              child: const Text('编辑'),
            ),
          ),
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(find.text('编辑'));
      await tester.pumpAndSettle();
    }

    final send = find.byKey(const ValueKey('preview-sendDanmaku'));
    final topRight = find.byKey(
      const ValueKey(FullscreenControlPosition.topRight),
    );
    await open();
    expect(find.text('左上'), findsNothing);
    expect(find.text('放入控件'), findsOneWidget);
    final camera = find.byKey(const ValueKey('preview-screenshot'));
    await tester.tap(camera);
    await tester.pump();
    await tester.tap(find.text('放入控件'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: topRight, matching: camera), findsOneWidget);
    await tester.tap(camera);
    await tester.pump();
    await tester.tap(find.byTooltip('将截帧放回右侧'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: topRight, matching: camera), findsNothing);
    final start = tester.getCenter(send);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(tester.getCenter(topRight));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.descendant(of: topRight, matching: send), findsOneWidget);
    await tester.tap(find.text('快捷项'));
    await tester.pumpAndSettle();
    expect(find.text('更多设置中的快捷项'), findsOneWidget);
    await tester.tap(find.text('控件布局'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: topRight, matching: send), findsOneWidget);
    final hide = await tester.startGesture(tester.getCenter(send));
    await tester.pump(const Duration(milliseconds: 600));
    await hide.moveTo(tester.getCenter(find.text('已隐藏')));
    await tester.pump();
    expect(find.text('松手隐藏'), findsOneWidget);
    await hide.up();
    await tester.pumpAndSettle();
    expect(find.descendant(of: topRight, matching: send), findsNothing);
    expect(
      FullscreenControlPositions.current.positionOf(.sendDanmaku),
      FullscreenControlPosition.bottomRight,
    );
    final time = find.byKey(const ValueKey('preview-time'));
    final insert = await tester.startGesture(tester.getCenter(send));
    await tester.pump(const Duration(milliseconds: 600));
    await insert.moveTo(tester.getCenter(time));
    await tester.pump();
    expect(find.byKey(const ValueKey('fullscreen-insertion')), findsOneWidget);
    await insert.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(send).dx, lessThan(tester.getCenter(time).dx));
    final play = find.byKey(const ValueKey('preview-playOrPause'));
    final reorder = await tester.startGesture(tester.getCenter(send));
    await tester.pump(const Duration(milliseconds: 600));
    await reorder.moveTo(tester.getCenter(play));
    await tester.pump();
    await reorder.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(time).dx, lessThan(tester.getCenter(send).dx));
    expect(tester.getCenter(send).dx, lessThan(tester.getCenter(play).dx));
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await open();
    await tester.tap(send);
    await tester.pump();
    await tester.tap(
      find.descendant(of: topRight, matching: find.text('放入控件')),
    );
    await tester.pumpAndSettle();
    expect(find.descendant(of: topRight, matching: send), findsOneWidget);
    await tester.tap(send);
    await tester.pump();
    await tester.tap(find.text('隐藏'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: topRight, matching: send), findsNothing);
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pump();
    await tester.tap(
      find.descendant(of: topRight, matching: find.text('放入控件')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成编辑'));
    await tester.pumpAndSettle();
    expect(
      FullscreenControlPositions.current.positionOf(.sendDanmaku),
      FullscreenControlPosition.topRight,
    );
    expect(FullscreenPanelConfig.bottom.isVisible(.sendDanmaku), isTrue);
  });

  test('screenshot respects the existing switch and side placement', () async {
    await GStorage.putSetting(SettingBoxKey.showFsScreenshotBtn, false);
    expect(FullscreenPanelConfig.bottom.isVisible(.screenshot), isFalse);
    final positions = FullscreenControlPositions.decode({'speed': 'sideRight'});
    expect(positions.positionOf(.speed), FullscreenControlPosition.bottomRight);
    expect(
      positions.positionOf(.screenshot),
      FullscreenControlPosition.sideRight,
    );
    positions.move(.screenshot, .topRight);
    expect(positions.encode(), {'screenshot': 'topRight'});
  });

  testWidgets('title uses actual free space with fixed battery and clock', (
    tester,
  ) async {
    Future<void> render(double width) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FullscreenTopBar(
            back: const Text('B'),
            more: const Text('M'),
            left: const [],
            title: const SizedBox.expand(key: ValueKey('title')),
            status: const FullscreenDeviceStatus(time: '12:34', battery: 100),
            right: [
              SizedBox(width: width),
              const SizedBox.shrink(),
            ],
          ),
        ),
      ),
    );
    await render(40);
    final title = find.byKey(const ValueKey('title'));
    final original = tester.getSize(title).width;
    final clock = tester.getCenter(find.text('12:34'));
    await render(132);
    expect(tester.getSize(title).width, original - 92);
    expect(tester.getCenter(find.text('12:34')), clock);
    final battery = find.descendant(
      of: find.byType(FullscreenDeviceStatus),
      matching: find.byType(Row),
    );
    expect(tester.getCenter(battery).dx, closeTo(clock.dx, .01));
    expect(tester.getCenter(battery).dy, greaterThan(clock.dy));
  });

  testWidgets('top controls scroll between fixed actions with a cutout', (
    tester,
  ) async {
    var tapped = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: .topLeft,
            child: SizedBox(
              width: 320,
              child: MediaQuery(
                data: const MediaQueryData(
                  viewPadding: EdgeInsets.only(top: 24, left: 32),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 32),
                  child: FullscreenTopBar(
                    back: TextButton(
                      onPressed: () => tapped = 'back',
                      child: const Text('B'),
                    ),
                    more: TextButton(
                      onPressed: () => tapped = 'more',
                      child: const Text('M'),
                    ),
                    title: const Text('标题'),
                    left: [
                      for (var i = 0; i < 9; i++)
                        TextButton(
                          onPressed: () => tapped = 'L$i',
                          child: Text('L$i'),
                        ),
                    ],
                    right: [
                      for (var i = 0; i < 9; i++)
                        TextButton(
                          onPressed: () => tapped = 'R$i',
                          child: Text('R$i'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final back = find.text('B');
    final more = find.text('M');
    final backPosition = tester.getCenter(back);
    final morePosition = tester.getCenter(more);
    final titlePosition = tester.getCenter(find.text('标题'));
    expect(backPosition.dx, greaterThan(32));
    expect(backPosition.dy, greaterThan(24));
    await tester.tap(find.text('L0'));
    expect(tapped, 'L0');
    await tester.tap(find.text('R0'));
    expect(tapped, 'R0');
    final left = find.byKey(const PageStorageKey('fullscreen-top-left'));
    await tester.drag(left, const Offset(-800, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('L8'));
    expect(tapped, 'L8');
    expect(tester.getCenter(back), backPosition);
    expect(tester.getCenter(more), morePosition);
    expect(tester.getCenter(find.text('标题')), titlePosition);
    expect(tester.takeException(), isNull);
  });

  test('saved placements accept the new map and preserve old defaults', () {
    const key = SettingBoxKey.fullscreenControlPositions;
    const map = {'speed': 'topRight', 'qa': 'unknown'};
    expect(readSettingsBox({key: map}, 'setting'), {key: map});
    expect(
      () => readSettingsBox({
        key: {'speed': 0},
      }, 'setting'),
      throwsFormatException,
    );
    final legacy = FullscreenControlPositions.decode({'qa': 'topLeft'});
    expect(legacy.encode(), {'qa': 'topRight'});
    final positions = FullscreenControlPositions.decode(map);
    expect(positions.positionOf(.speed), FullscreenControlPosition.topRight);
    expect(positions.positionOf(.qa), FullscreenControlPosition.bottomRight);
    expect(
      positions.positionOf(.playOrPause),
      FullscreenControlPosition.bottomLeft,
    );
    positions.move(.speed, .bottomRight);
    expect(positions.encode(), isEmpty);
  });
}
