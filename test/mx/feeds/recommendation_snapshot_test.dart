import 'dart:async';
import 'dart:typed_data';

import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/mx/feeds/recommendation_snapshot.dart';
import 'package:PiliPlus/pages/rcmd/controller.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

class _Feed extends RcmdController {
  @override
  Object? get dataScope => null;
}

class _Recommendations extends RcmdController {
  @override
  Object? get dataScope => null;

  final requested = <int>[];
  final responses = <Completer<LoadingState>>[];

  @override
  Future<LoadingState> customGetData() {
    requested.add(page);
    final response = Completer<LoadingState>();
    responses.add(response);
    return response.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
  });
  tearDownAll(Hive.close);
  final now = DateTime.utc(2026, 12, 2);
  const scope = '1:1:app';

  test(
    'pull count spans pages, skipping duplicates and keeping the previous feed',
    () async {
      GStorage.localCache = await Hive.openBox(
        'localCache',
        bytes: Uint8List(0),
      );
      await GStorage.putSetting(SettingBoxKey.homeRefreshCount, 4);
      addTearDown(
        () => GStorage.setting.delete(SettingBoxKey.homeRefreshCount),
      );
      final pages = [
        [1, 2],
        [2, 3, 3, 4],
        [4, 5, 6, 7],
      ];
      Request();
      Request.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/x/frontend/finger/spi') {
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: {
                    'code': 0,
                    'data': {'b_3': 'guest-id', 'b_4': 'guest-id-4'},
                  },
                ),
              );
              return;
            }
            final ids = pages.removeAt(0);
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'code': 0,
                  'data': {
                    'items': [
                      for (final id in ids)
                        {
                          'param': '$id',
                          'title': 'video $id',
                          'card_goto': 'av',
                          'can_play': 1,
                          'cover_left_text_1': '100',
                          'cover_left_text_2': '10',
                        },
                    ],
                  },
                },
              ),
            );
          },
        ),
      );
      final controller = _Feed()
        ..page = 0
        ..savedRcmdTip = true
        ..enableSaveLastData = true;
      addTearDown(controller.onClose);
      await controller.queryData();
      await controller.onRefresh();
      expect(controller.lastRefreshAt, 4);
      expect(controller.loadingState.value.data!.map((e) => e.aid), [
        3,
        4,
        5,
        6,
        1,
        2,
      ]);
      expect(pages, isEmpty);
    },
  );

  test('snapshots preserve card fields and cap the number of prior items', () {
    final items = [
      for (var index = 0; index < 31; index++)
        {
          'title': 'card $index',
          'player_args': {'cid': index},
        },
    ];
    final encoded = RecommendationSnapshot.encode(scope, items, now: now);
    final decoded = RecommendationSnapshot.decode(encoded, scope, now: now);
    expect(decoded, items.take(24).toList());
  });

  test('a snapshot can only be shown for its own account and source', () {
    final encoded = RecommendationSnapshot.encode(
      scope,
      [
        {'title': 'private feed card'},
      ],
      now: now,
    );
    expect(RecommendationSnapshot.decode(encoded, '2:1:app', now: now), isNull);
    expect(RecommendationSnapshot.decode(encoded, '1:2:app', now: now), isNull);
    expect(RecommendationSnapshot.decode(encoded, '1:1:web', now: now), isNull);
  });

  test('expired, future-dated and malformed snapshots are ignored', () {
    final encoded = RecommendationSnapshot.encode(scope, [], now: now);
    expect(
      RecommendationSnapshot.decode(
        encoded,
        scope,
        now: now.add(const Duration(hours: 6)),
      ),
      isNull,
    );
    expect(
      RecommendationSnapshot.decode(
        encoded,
        scope,
        now: now.subtract(const Duration(seconds: 1)),
      ),
      isNull,
    );
    expect(RecommendationSnapshot.decode('{broken', scope, now: now), isNull);
  });

  for (final outcome in ['error', 'exception', 'empty']) {
    test('snapshot releases pagination after background $outcome', () async {
      final controller = _Recommendations()
        ..page = 0
        ..applySnapshot(['cached']);
      addTearDown(controller.onClose);
      final refresh = controller.queryData();
      final queued = controller.onLoadMore();
      final first = controller.responses.single;
      switch (outcome) {
        case 'error':
          first.complete(const Error('offline'));
        case 'exception':
          first.completeError(StateError('offline'));
        default:
          first.complete(const Success(<String>[]));
      }
      await refresh;
      await Future<void>.delayed(Duration.zero);
      expect(controller.requested, [0, 0]);
      expect(controller.loadingState.value.dataOrNull, ['cached']);
      controller.responses.last.complete(const Success(['cached', 'fresh']));
      await queued;
      expect(controller.loadingState.value.dataOrNull, ['cached', 'fresh']);
      expect(controller.page, 1);
    });
  }

  test(
    'upward pagination skips filtered pages and keeps unique cards in order',
    () async {
      final controller = _Recommendations()..page = 1;
      controller.loadingState.value = const Success(['old']);
      addTearDown(controller.onClose);
      final load = controller.loadMoreFromScroll();
      expect(controller.loadMoreFromScroll(), same(load));
      await Future<void>.delayed(Duration.zero);
      controller.responses.last.complete(const Success(['old']));
      await Future<void>.delayed(Duration.zero);
      controller.responses.last.complete(const Success(<String>[]));
      await Future<void>.delayed(Duration.zero);
      controller.responses.last.complete(const Success(['old', 'new', 'new']));
      await load;
      expect(controller.requested, [1, 2, 3]);
      expect(controller.loadingState.value.dataOrNull, ['old', 'new']);
    },
  );

  testWidgets(
    'pagination continues after queuing new cards for a scrolled feed',
    (
      tester,
    ) async {
      final controller = _Recommendations()
        ..page = 0
        ..applySnapshot(['cached']);
      addTearDown(controller.onClose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            controller: controller.scrollController,
            child: const SizedBox(height: 2000),
          ),
        ),
      );
      controller.scrollController.jumpTo(100);
      final refresh = controller.queryData();
      controller.responses.single.complete(const Success(['cached', 'fresh']));
      await refresh;
      expect(controller.hasFreshRecommendations, isTrue);
      final load = controller.onLoadMore();
      await tester.pump();
      expect(controller.requested, [0, 1]);
      expect(controller.hasFreshRecommendations, isFalse);
      expect(controller.scrollController.offset, 100);
      controller.responses.last.complete(const Success(['next']));
      await load;
      expect(controller.loadingState.value.dataOrNull, [
        'cached',
        'fresh',
        'next',
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'pull refresh waits for paging and cancels the rest of its batch',
    () async {
      final controller = _Recommendations()
        ..page = 1
        ..enableSaveLastData = false;
      controller.loadingState.value = const Success(['old']);
      addTearDown(controller.onClose);

      final load = controller.loadMoreFromScroll();
      await Future<void>.delayed(Duration.zero);
      expect(controller.requested, [1]);
      final refresh = controller.onRefresh();
      expect(controller.onRefresh(), same(refresh));
      controller.responses.single.complete(const Success(['older']));
      await load;
      await Future<void>.delayed(Duration.zero);

      expect(controller.requested, [1, 0]);
      controller.responses.last.complete(const Success(['new']));
      await refresh;
      expect(controller.loadingState.value.dataOrNull, ['new']);
    },
  );

  test(
    'rule changes replace the feed and ignore an older in-flight response',
    () async {
      final controller = _Recommendations()..onInit();
      addTearDown(controller.onClose);
      final previous = controller.responses.single;
      await GStorage.putSetting(SettingBoxKey.personalRecommendationRules, {
        'minViews': 200,
      });
      await Future<void>.delayed(Duration.zero);
      expect(controller.responses, hasLength(2));
      previous.complete(const Success(['old rules']));
      controller.responses.last.complete(const Success(['new rules']));
      await Future<void>.delayed(Duration.zero);
      expect(controller.loadingState.value.dataOrNull, ['new rules']);
      await GStorage.putSetting(SettingBoxKey.personalRecommendationRules, {
        'minViews': 200,
        'showShortcut': false,
      });
      expect(controller.responses, hasLength(2));
    },
  );
}
