import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/mx/appearance/main_wallpaper.dart';
import 'package:PiliPlus/mx/appearance/wallpaper_pages.dart';
import 'package:PiliPlus/router/app_pages.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

Future<Uint8List> _imageBytes(int width, int height, ui.Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color, .src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final bytes = (await image.toByteData(format: .png))!.buffer.asUint8List();
  image.dispose();
  picture.dispose();
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory settingsDirectory;
  setUpAll(() async {
    settingsDirectory = await Directory.systemTemp.createTemp('pili-toolbar-');
    GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
  });
  tearDownAll(() async {
    await Hive.close();
    await settingsDirectory.delete(recursive: true);
  });

  test(
    'page selector covers every named page and preserves the legacy scope',
    () {
      for (final route in Routes.getPages.where((p) => p.name != '/')) {
        expect(wallpaperPages, contains(route.name));
      }
      final active = wallpaperPages.keys.where(
        (page) => MainWallpaper.applies({}, page),
      );
      expect(active, unorderedEquals(['/home', '/mine', '/dynamics']));
      expect(MainWallpaper.pageKey('/dynamicDetail-Copy'), '/dynamicDetail');
      expect(MainWallpaper.pageKey('/mall/cart'), '/mall');
      expect(MainWallpaper.pageKey(null), '/other');
    },
  );

  testWidgets(
    'independent theme colors and page opt-out keep the child mounted',
    (tester) async {
      final old = MainWallpaper.style.value;
      addTearDown(() => MainWallpaper.style.value = old);
      final key = GlobalKey();
      MainWallpaper.style.value = {
        ...old,
        'light.kind': 1,
        'dark.kind': 1,
        'light.color': 0xffe3f1ff,
        'dark.color': 0xff202733,
        'page:/fav': 1,
        'dark.zoom': 145,
      };
      expect(
        MainWallpaper.parameter(MainWallpaper.style.value, .light, 'zoom'),
        100,
      );
      expect(
        MainWallpaper.parameter(MainWallpaper.style.value, .dark, 'zoom'),
        145,
      );
      Element? mountedPage;
      for (final mode in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            themeAnimationDuration: Duration.zero,
            theme: ThemeData(brightness: mode),
            home: PageBackground(
              page: '/fav',
              child: Material(key: key, child: const SizedBox.expand()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        mountedPage ??= key.currentContext! as Element;
        expect(key.currentContext, same(mountedPage));
        expect(Theme.of(key.currentContext!).canvasColor, Colors.transparent);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is ColoredBox &&
                w.color == MainWallpaper.color(MainWallpaper.style.value, mode),
          ),
          findsOneWidget,
        );
      }
      MainWallpaper.style.value = {
        ...MainWallpaper.style.value,
        'page:/fav': 0,
      };
      await tester.pumpAndSettle();
      expect(key.currentContext, same(mountedPage));
      expect(
        Theme.of(key.currentContext!).canvasColor,
        isNot(Colors.transparent),
      );
      expect(ToolbarWallpaper.isVisible(key.currentContext!), isFalse);
    },
  );

  test(
    'writing a theme image never replaces the shared or opposite file',
    () async {
      final light = MainWallpaper(settingsDirectory, mode: .light);
      final dark = MainWallpaper(settingsDirectory, mode: .dark);
      final original = MainWallpaper(settingsDirectory);
      await original.replace(await _imageBytes(2, 2, const Color(0xffffffff)));
      final bytes = await original.selected.value!.readAsBytes();
      await dark.replace(await _imageBytes(4, 3, const Color(0xff121212)));
      expect(await original.selected.value!.readAsBytes(), bytes);
      expect(light.selected.value, isNull);
      expect(
        MainWallpaper(settingsDirectory, mode: .dark).selected.value!.path,
        dark.selected.value!.path,
      );
    },
  );

  testWidgets('wallpaper uses the acrylic tint without adding a filter', (
    tester,
  ) async {
    // The file lifecycle and decoding are covered by the persistence tests.
    final file = File('${settingsDirectory.path}/example.png');
    for (final brightness in Brightness.values) {
      final scheme = ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: brightness,
      );
      for (final enabled in [false, true]) {
        await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.advancedMaterials, enabled),
        );
        await tester.pumpWidget(
          MaterialApp(
            themeAnimationDuration: Duration.zero,
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [AdvancedMaterials.theme(scheme)],
            ),
            home: MainWallpaperImage(file: file),
          ),
        );
        expect(
          tester.widget<Image>(find.byType(Image)).color,
          (enabled ? AdvancedMaterials.tint(scheme) : scheme.surface)
              .withValues(alpha: .8),
        );
        expect(find.byType(BackdropFilter), findsNothing);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('toolbar at rest lets the selected wallpaper show through', (
    tester,
  ) async {
    final controller = TabController(length: 1, vsync: tester);
    addTearDown(controller.dispose);
    final wall = ValueNotifier(false);
    addTearDown(wall.dispose);
    const surface = Color(0xff123456);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: const ColorScheme.light(surface: surface),
        ),
        home: ValueListenableBuilder(
          valueListenable: wall,
          builder: (_, visible, child) =>
              ToolbarWallpaper(visible: visible, child: child!),
          child: ScrollUnderToolbar(
            extent: 48,
            controller: controller,
            pages: const [SizedBox()],
            underlaps: const {0},
            leadingSpaces: const {},
            toolbar: const SizedBox(),
          ),
        ),
      ),
    );
    Color backing() => tester
        .widget<ColoredBox>(
          find.descendant(
            of: find.byType(ScrollUnderToolbar),
            matching: find.byType(ColoredBox),
          ),
        )
        .color;
    expect(backing(), surface);
    wall.value = true;
    await tester.pump();
    expect(backing(), Colors.transparent);
    wall.value = false;
    await tester.pump();
    expect(backing(), surface);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'thumbnail bounds preserve its ratio and a new file invalidates its key',
    (tester) async {
      final path = '${settingsDirectory.path}/preview.png';
      Future<ResizeImage> show(File file) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MainWallpaperImage(
              file: file,
              cacheWidth: 240,
              cacheHeight: 135,
            ),
          ),
        );
        return tester.widget<Image>(find.byType(Image)).image as ResizeImage;
      }

      final file = File(path);
      final first = await show(file);
      expect(
        (first.width, first.height, first.policy),
        (240, 135, ResizeImagePolicy.fit),
      );
      expect((await show(file)).imageProvider, first.imageProvider);
      expect(
        (await show(File(path))).imageProvider,
        isNot(first.imageProvider),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'serializes replace and remove with a missing parent directory',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'pili-wallpaper-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final nested = Directory('${directory.path}/nested');
      final wallpaper = MainWallpaper(nested);
      await wallpaper.remove();

      final first = await _imageBytes(2, 1, const ui.Color(0xffb86c38));
      final last = await _imageBytes(1, 2, const ui.Color(0xff148068));
      await Future.wait([
        wallpaper.replace(first),
        wallpaper.remove(),
        wallpaper.replace(last),
      ]);

      final codec = await ui.instantiateImageCodec(
        await wallpaper.selected.value!.readAsBytes(),
      );
      final frame = await codec.getNextFrame();
      expect((frame.image.width, frame.image.height), (1, 2));
      frame.image.dispose();
      codec.dispose();
      expect(await nested.list().length, 1);
      await wallpaper.selected.value!.delete();
      await wallpaper.remove();
      expect(wallpaper.selected.value, isNull);
    },
  );

  test('imports, replaces and removes a persistent bounded image', () async {
    final directory = await Directory.systemTemp.createTemp('pili-wallpaper-');
    addTearDown(() => directory.delete(recursive: true));
    final wallpaper = MainWallpaper(directory);
    expect(wallpaper.selected.value, isNull);

    await wallpaper.replace(
      await _imageBytes(2400, 800, const ui.Color(0xffb86c38)),
    );
    final first = wallpaper.selected.value!;
    final firstBytes = await first.readAsBytes();
    final codec = await ui.instantiateImageCodec(firstBytes);
    final frame = await codec.getNextFrame();
    expect((frame.image.width, frame.image.height), (1920, 640));
    frame.image.dispose();
    codec.dispose();
    expect(MainWallpaper(directory).selected.value?.path, first.path);

    await expectLater(
      wallpaper.replace(Uint8List.fromList([0, 1, 2])),
      throwsFormatException,
    );
    expect(wallpaper.selected.value, same(first));
    expect(await first.readAsBytes(), firstBytes);

    final pending = File('${first.path}.interrupted.tmp');
    final unrelated = File('${directory.path}/outside.tmp');
    await pending.writeAsString('partial wallpaper');
    await unrelated.writeAsString('keep');
    await wallpaper.replace(
      await _imageBytes(800, 2400, const ui.Color(0xff148068)),
    );
    final next = wallpaper.selected.value!;
    expect(next, isNot(same(first)));
    expect(await next.readAsBytes(), isNot(firstBytes));
    expect(pending.existsSync(), isFalse);
    expect(await unrelated.readAsString(), 'keep');
    await unrelated.delete();
    expect(await directory.list().length, 1);

    await wallpaper.remove();
    expect(wallpaper.selected.value, isNull);
    expect(MainWallpaper(directory).selected.value, isNull);
    expect(await directory.list().isEmpty, isTrue);
  });
}
