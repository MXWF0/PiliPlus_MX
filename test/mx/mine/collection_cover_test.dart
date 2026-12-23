import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/motion/cover_motion.dart';
import 'package:PiliPlus/models_new/fav/fav_folder/list.dart';
import 'package:PiliPlus/mx/appearance/main_wallpaper.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/pages/fav/video/widgets/item.dart';
import 'package:PiliPlus/pages/mine/widgets/fav_item.dart';
import 'package:PiliPlus/router/layered_page_transition.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

class _TrackCoverAttachment extends StatefulWidget {
  const _TrackCoverAttachment({super.key, required this.onDeactivate});

  final VoidCallback onDeactivate;

  @override
  State<_TrackCoverAttachment> createState() => _TrackCoverAttachmentState();
}

class _TrackCoverAttachmentState extends State<_TrackCoverAttachment> {
  @override
  void deactivate() {
    widget.onDeactivate();
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  late Directory directory;
  late File wallpaper;
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
  );
  final provider = MemoryImage(bytes);

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('pili-collection-cover-');
    wallpaper = await File('${directory.path}/wallpaper.png')
        .writeAsBytes(bytes);
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('setting');
    await GStorage.setting.put(SettingBoxKey.coverPageTransition, true);
    LayeredPageTransitions.install();
  });
  tearDown(Get.reset);
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('cover actions never overlap, even on reversal', (tester) async {
    final progress = AnimationController(vsync: tester);
    addTearDown(progress.dispose);
    const oldKey = ValueKey('outgoing');
    const newKey = ValueKey('incoming');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            CoverUnderlayProgress(
              opacity: ReverseAnimation(progress),
              child: const MxCoverActions(
                child: SizedBox.square(key: oldKey, dimension: 40),
              ),
            ),
            CoverUnderlayProgress(
              opacity: kAlwaysCompleteAnimation,
              arrival: progress,
              child: const MxCoverActions(
                child: SizedBox.square(key: newKey, dimension: 40),
              ),
            ),
          ],
        ),
      ),
    );
    for (final t in [0.0, .35, .5, .72, 1.0, .6, .42, 0.0]) {
      progress.value = t;
      await tester.pump();
      expect(tester.getRect(find.byKey(oldKey)).width > 0, t < .5);
      expect(tester.getRect(find.byKey(newKey)).width > 0, t > .5);
    }
  });

  testWidgets(
    'cover transition keeps its attached child at both zero crossings',
    (
      tester,
    ) async {
      final secondary = AnimationController(vsync: tester);
      final key = GlobalKey();
      final route = MaterialPageRoute<void>(builder: (_) => const SizedBox());
      addTearDown(secondary.dispose);
      addTearDown(route.dispose);
      var deactivations = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) =>
                const CoverPageTransitionsBuilder().buildTransitions(
                  route,
                  context,
                  kAlwaysCompleteAnimation,
                  secondary,
                  _TrackCoverAttachment(
                    key: key,
                    onDeactivate: () => deactivations++,
                  ),
                ),
          ),
        ),
      );
      final underlay = tester
          .widget<CoverUnderlayProgress>(
            find.byType(CoverUnderlayProgress),
          )
          .opacity;
      final state = key.currentState;
      for (final value in [.5, 1.0, .5, 0.0]) {
        secondary.value = value;
        await tester.pump();
        expect(key.currentState, same(state));
        expect(deactivations, 0);
        expect(
          tester
              .widget<CoverUnderlayProgress>(
                find.byType(CoverUnderlayProgress),
              )
              .opacity,
          same(underlay),
        );
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final grid in [false, true]) {
    testWidgets('folder from ${grid ? 'grid' : 'Mine'} flies and returns', (
      tester,
    ) async {
      final folder = FavFolderInfo(id: 42, title: 'Weekend');
      late Object? arguments;
      late StateSetter rebuild;
      const shuttleKey = ValueKey('folder-shuttle');
      await tester.pumpWidget(
        GetMaterialApp(
          getPages: [
            GetPage(
              name: '/',
              page: () => Scaffold(
                body: Stack(
                  fit: .expand,
                  children: [
                    MainWallpaperImage(file: wallpaper),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: SizedBox(
                        width: grid ? 380 : 180,
                        height: 165,
                        child: StatefulBuilder(
                          builder: (_, setState) {
                            rebuild = setState;
                            return grid
                                ? FavVideoItem(
                                    item: folder,
                                    onFolderClosed: (_) {},
                                  )
                                : FavFolderItem(item: folder, onPop: () {});
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            GetPage(
              name: '/favDetail',
              page: () {
                arguments = Get.arguments;
                final data =
                    (arguments as Map)['coverTransition']
                        as CoverTransitionData;
                return Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 130,
                    height: 85,
                    child: Hero(
                      tag: data.tag,
                      flightShuttleBuilder: (_, _, _, _, _) =>
                          CoverVisual(key: shuttleKey, data: data),
                      child: CoverVisual(data: data),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final source = find.byType(NetworkImgLayer);
      tester.widget<NetworkImgLayer>(source).onImageReady!(provider);
      final tag = tester.widget<Hero>(find.byType(Hero)).tag;
      final initialCenter = tester.getCenter(source);
      expect(
        find.ancestor(
          of: find.textContaining(folder.title),
          matching: find.byType(Hero),
        ),
        findsNothing,
      );
      final wallpaperFade = find.descendant(
        of: find.byType(MainWallpaperImage),
        matching: find.byType(FadeTransition),
      );
      expect(tester.widget<FadeTransition>(wallpaperFade).opacity.value, 1);

      await tester.tap(source);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect((arguments as Map)['folder'], same(folder));
      final cover =
          (arguments as Map)['coverTransition'] as CoverTransitionData;
      expect(cover.tag, tag);
      expect(cover.image, same(provider));
      expect(
        tester.getCenter(find.byKey(shuttleKey)).dy,
        allOf(greaterThan(50), lessThan(initialCenter.dy)),
      );
      expect(
        tester.widget<FadeTransition>(wallpaperFade).opacity.value,
        allOf(greaterThan(0), lessThan(1)),
      );
      await tester.pumpAndSettle();

      Get.back();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        tester.getCenter(find.byKey(shuttleKey)).dy,
        allOf(greaterThan(50), lessThan(initialCenter.dy)),
      );
      expect(
        tester.widget<FadeTransition>(wallpaperFade).opacity.value,
        allOf(greaterThan(0), lessThan(1)),
      );
      await tester.pumpAndSettle();
      rebuild(() {});
      await tester.pump();
      expect(tester.widget<Hero>(find.byType(Hero)).tag, tag);
      expect(tester.getCenter(source), initialCenter);
      expect(tester.widget<FadeTransition>(wallpaperFade).opacity.value, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
