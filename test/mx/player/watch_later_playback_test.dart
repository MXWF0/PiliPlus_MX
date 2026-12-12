import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/models_new/video/video_detail/dimension.dart';
import 'package:PiliPlus/mx/design/mx_notice_entrance.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/player/playlist_notice_bar.dart';
import 'package:PiliPlus/mx/player/watch_later_playback.dart';
import 'package:PiliPlus/mx/player/watch_later_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('watch later opens the selected video with its queue cursor', (
    tester,
  ) async {
    Map<dynamic, dynamic>? arguments;
    final item = LaterItemModel(
      bvid: 'BV1xx411c7mD',
      aid: 42,
      cid: 100,
      dimension: Dimension(width: 720, height: 1280),
    );
    await tester.pumpWidget(
      GetMaterialApp(
        home: Builder(
          builder: (context) => Material(
            child: TextButton(
              onPressed: () => openWatchLaterVideo(
                item,
                arguments: watchLaterPlaybackArguments(
                  playAll: true,
                  mid: 7,
                  aid: item.aid,
                  count: 30,
                ),
              ),
              child: const Text('打开预览视频'),
            ),
          ),
        ),
        getPages: [
          GetPage(
            name: '/videoV',
            page: () {
              arguments = Get.arguments;
              return const Material(child: Text('播放页'));
            },
          ),
        ],
      ),
    );
    await tester.tap(find.text('打开预览视频'));
    await tester.pumpAndSettle();
    expect(arguments, containsPair('sourceType', SourceType.watchLater));
    expect(arguments, containsPair('favTitle', '稍后再看'));
    expect(arguments, containsPair('mediaId', 7));
    expect(arguments, containsPair('count', 30));
    expect(arguments, containsPair('isContinuePlaying', true));
    expect(arguments, containsPair('oid', 42));
    expect(arguments, containsPair('cid', 100));
    expect(arguments, containsPair('isVertical', true));
    expect(
      watchLaterPlaybackArguments(playAll: false, mid: 7, count: 30, aid: 42),
      const {'viewLater': true},
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'vertical video sheet stops at the released height and can scroll',
    (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var allowVideoTouch = false;
      var videoTaps = 0;
      var videoBottom = 500.0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 220,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => videoTaps++,
                    ),
                  ),
                  Center(
                    child: PlaylistNoticeBar(
                      title: '稍后再看',
                      onTap: (context) => showWatchLaterSheet(
                        context,
                        videoBottom: videoBottom,
                        allowVideoTouch: allowVideoTouch,
                        buildPlaylist: (scrollController) => ListView.builder(
                          controller: scrollController,
                          itemExtent: 110,
                          itemCount: 30,
                          itemBuilder: (_, index) => Text('视频 ${index + 1}'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('稍后再看'));
      await tester.pumpAndSettle();
      final surface = find.byType(WeekoSheetSurface);
      final handle = find.byType(WeekoSheetHandle);
      final startHeight = tester.getSize(surface).height;
      expect(startHeight, closeTo(300, 1));
      expect(tester.getTopLeft(surface).dy, videoBottom);
      expect(tester.getSize(handle).height, 16);
      expect(
        tester.getSize(find.bySemanticsLabel('拖动调整播放列表高度')).height,
        WeekoStyle.minActionHeight,
      );
      await tester.tapAt(tester.getCenter(handle));
      await tester.pumpAndSettle();
      expect(tester.getSize(surface).height, startHeight);
      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(tester.getSize(surface).height, startHeight);
      expect(find.text('视频 1').hitTestable(), findsNothing);
      await tester.dragFrom(tester.getCenter(handle), const Offset(0, -150));
      await tester.pumpAndSettle();
      final intermediateHeight = tester.getSize(surface).height;
      expect(intermediateHeight, inExclusiveRange(420, 455));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getSize(surface).height, intermediateHeight);

      await tester.dragFrom(tester.getCenter(handle), const Offset(0, 520));
      await tester.pumpAndSettle();
      expect(surface, findsNothing);

      await tester.tap(find.text('稍后再看'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(40, 40));
      await tester.pumpAndSettle();
      expect(surface, findsNothing);
      expect(videoTaps, 0);

      allowVideoTouch = true;
      videoBottom = 250;
      await tester.tap(find.text('稍后再看'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(surface).dy, videoBottom);
      await tester.tapAt(const Offset(40, 40));
      await tester.pumpAndSettle();
      expect(surface, findsOneWidget);
      expect(videoTaps, 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(surface, findsNothing);
    },
  );

  testWidgets('notice entrance respects reduced motion', (tester) async {
    for (final disabled in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(disabled),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: disabled),
            child: child!,
          ),
          home: const Scaffold(body: MxNoticeEntrance(child: Text('提示'))),
        ),
      );
      final notice = find.text('提示');
      final initialTop = tester.getTopLeft(notice).dy;
      await tester.pumpAndSettle();
      final delta = initialTop - tester.getTopLeft(notice).dy;
      expect(delta, closeTo(disabled ? 0 : 10, .01));
    }
  });
}
