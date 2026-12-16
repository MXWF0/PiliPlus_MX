import 'package:PiliPlus/models/home/rcmd/result.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/mx/feeds/recommendation_rules.dart';
import 'package:PiliPlus/mx/feeds/recommendation_rules_sheet.dart';
import 'package:PiliPlus/mx/storage/settings_snapshot.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime.utc(2026, 12, 10);
  final recent =
      now.subtract(const Duration(days: 7)).millisecondsSinceEpoch ~/ 1000;
  PersonalRecommendationFilter filter(
    RecommendationRules rules, {
    bool app = false,
  }) => PersonalRecommendationFilter(rules, app: app, now: now);
  RcmdVideoItemModel web({
    String title = '节目',
    int? views = 100,
    int? likes = 20,
    int? published,
    int duration = 20,
    Object? followed,
  }) => RcmdVideoItemModel.fromJson({
    'title': title,
    'duration': duration,
    'pubdate': published,
    'owner': {'mid': 42, 'name': 'Sample UP'},
    'stat': {'view': views, 'like': likes},
    'is_followed': followed,
  });

  test('numeric cutoffs retain equal and unknown values', () {
    final rules = filter(
      const RecommendationRules(
        minViews: 100,
        minLikes: 20,
        minSeconds: 20,
        maxAgeDays: 7,
      ),
    );
    expect(rules.blocks(web(published: recent)), isFalse);
    expect(rules.blocks(web(views: 99)), isTrue);
    expect(rules.blocks(web(likes: 19)), isTrue);
    expect(rules.blocks(web(duration: 19)), isTrue);
    expect(rules.blocks(web(published: recent - 1)), isTrue);
    expect(rules.blocks(web(views: null, likes: null, duration: 0)), isFalse);
  });

  test(
    'matches literal or regex titles and exact names or UIDs with exemption',
    () {
      final rules = filter(
        const RecommendationRules(
          titles: ['A+B', r'/part\d+/'],
        ),
      );
      expect(rules.blocks(web(title: 'a+b 正片')), isTrue);
      expect(rules.blocks(web(title: 'Part12')), isTrue);
      expect(rules.blocks(web(title: 'AAAB')), isFalse);
      expect(rules.blocks(web(title: 'Part12', followed: true)), isFalse);
      expect(
        filter(const RecommendationRules(uploaders: ['sample up']))
            .blocks(web()),
        isTrue,
      );
      expect(
        filter(const RecommendationRules(uploaders: ['Sample'])).blocks(web()),
        isFalse,
      );
      expect(
        filter(
          const RecommendationRules(uploaders: ['42'], exemptFollowed: false),
        ).blocks(web(followed: 1)),
        isTrue,
      );
    },
  );

  test(
    'App rules detect tagged portrait cards and retain unavailable Web data',
    () {
      RcmdVideoItemAppModel app(String reason) =>
          RcmdVideoItemAppModel.fromJson({
            'title': '节选',
            'param': '170001',
            'card_goto': 'av',
            'args': {'tname': '知识'},
            'cover_left_text_1': '120',
            'cover_left_text_2': '0',
            'rcmd_reason': reason,
            'player_args': {'aid': 170001, 'duration': 90},
          });
      const rules = RecommendationRules(
        hidePortrait: true,
        minLikes: 200,
        maxAgeDays: 7,
      );
      final appFilter = filter(rules, app: true);
      expect(appFilter.blocks(app('竖屏｜精选')), isTrue);
      expect(appFilter.blocks(app('已关注·竖屏')), isFalse);
      expect(appFilter.blocks(app('精选')), isFalse);
      expect(filter(rules).blocks(app('竖屏')), isFalse);
      final zone = filter(const RecommendationRules(zones: ['知识']), app: true);
      expect(zone.blocks(app('精选')), isTrue);
      expect(zone.blocks(app('已关注')), isFalse);
    },
  );

  test('backup validates the personal rule map and UI flags do not alter conditions', () {
    const key = SettingBoxKey.personalRecommendationRules;
    expect(
      const RecommendationRules(
        showShortcut: false,
        warnWhenStrict: false,
      ).signature,
      const RecommendationRules().signature,
    );
    final stored = const RecommendationRules(
      titles: ['样片'],
      minViews: 20,
    ).encode();
    final backup = readSettingsBox({key: stored}, 'setting');
    expect(RecommendationRules.decode(backup[key]).titles, ['样片']);
    for (final invalid in [
      {
        'titles': ['/[a/'],
      },
      {'maxAgeDays': 3},
      {'minLikes': '20'},
    ]) {
      expect(
        () => readSettingsBox({key: invalid}, 'setting'),
        throwsFormatException,
      );
    }
  });

  test('old rules merge once and cleared rules stay cleared after saving', () {
    const key = SettingBoxKey.personalRecommendationRules;
    final stored = <String, Object>{
      key: {
        'titles': ['片段'],
        'minViews': 50,
        'minSeconds': 90,
      },
      SettingBoxKey.minPlayForRcmd: 100,
      SettingBoxKey.minDurationForRcmd: 30,
      SettingBoxKey.minLikeRatioForRecommend: 3,
      SettingBoxKey.exemptFilterForFollowed: false,
      SettingBoxKey.banWordForRecommend: r'^Part\d+|转发',
      SettingBoxKey.banWordForZone: '鬼畜|舞蹈',
      SettingBoxKey.applyFilterToRelatedVideos: false,
    };
    final merged = RecommendationRules.fromSettings((key) => stored[key]);
    expect(merged.minViews, 100);
    expect(merged.minSeconds, 90);
    expect(merged.minLikeRatio, 3);
    expect(merged.exemptFollowed, isFalse);
    expect(merged.applyToRelated, isFalse);
    expect(merged.titles, ['片段', r'/^Part\d+|转发/']);
    expect(merged.zones, ['/鬼畜|舞蹈/']);
    expect(filter(merged).blocks(web(title: 'part12')), isTrue);
    expect(filter(merged).blocksRelated(web(title: '转发')), isFalse);
    expect(
      filter(merged).blocksHotAndRank(
        title: '无关',
        views: 100,
        likes: 3,
        zone: '鬼畜',
      ),
      isTrue,
    );
    stored[key] = const RecommendationRules().encode();
    expect(
      RecommendationRules.fromSettings((key) => stored[key]).encode(),
      const RecommendationRules().encode(),
    );
  });

  test('shared and source-specific rules follow their configured scopes', () {
    final unified = filter(
      const RecommendationRules(
        minSeconds: 30,
        minLikeRatio: 3,
        minLikes: 20,
        uploaders: ['42'],
      ),
    );
    expect(unified.blocksRelated(web(likes: 3, duration: 30)), isFalse);
    expect(unified.blocksRelated(web(likes: 2, duration: 30)), isTrue);
    expect(unified.blocksRelated(web(likes: 20, duration: 29)), isTrue);
    expect(unified.blocks(web(likes: 3, duration: 30)), isTrue);
    expect(
      unified.blocksHotAndRank(
        title: '节目',
        views: 100,
        likes: 3,
        zone: null,
      ),
      isFalse,
    );
  });

  testWidgets('presets, validation and cancellation use the same draft', (
    tester,
  ) async {
    GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
    GStorage.localCache = await Hive.openBox('localCache', bytes: Uint8List(0));
    addTearDown(Hive.close);
    expect(Pref.recommendationRules.showShortcut, isFalse);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showRecommendationRules(context),
              child: const Text('打开筛选'),
            ),
          ),
        ),
      ),
    );
    final open = find.text('打开筛选');
    await tester.tap(open);
    await tester.pumpAndSettle();
    final views = find.widgetWithText(TextFormField, '最低播放量');
    final duration = find.widgetWithText(TextFormField, '最短视频时长');
    await tester.tap(find.byTooltip('最低播放量常用值'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('100 次'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(views).controller!.text, '100');
    await tester.showKeyboard(views);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: duration, matching: find.byType(EditableText)),
          )
          .focusNode
          .hasPrimaryFocus,
      isTrue,
    );
    await tester.enterText(views, 'abc');
    await tester.tap(find.text('应用筛选'));
    await tester.pumpAndSettle();
    expect(find.text('请输入最多 10 位的整数'), findsOneWidget);
    expect(Pref.recommendationRules.minViews, 0);
    await tester.enterText(views, '１００');
    await tester.tap(find.text('应用筛选'));
    await tester.pumpAndSettle();
    expect(Pref.recommendationRules.minViews, 100);
    await tester.tap(open);
    await tester.pumpAndSettle();
    await tester.enterText(views, '50');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(Pref.recommendationRules.minViews, 100);

    await tester.pumpWidget(
      const MaterialApp(home: CommonSetting(settingType: .recommendSetting)),
    );
    expect(find.text('个性推荐筛选'), findsNothing);
    expect(tester.widget<TextFormField>(views).controller!.text, '100');
    await Scrollable.ensureVisible(tester.element(views), alignment: .4);
    await tester.enterText(views, '200');
    expect(Pref.recommendationRules.minViews, 100);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(Pref.recommendationRules.minViews, 200);
    await Scrollable.ensureVisible(tester.element(duration), alignment: .4);
    await tester.tap(find.byTooltip('最短视频时长常用值'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 秒'));
    await tester.pumpAndSettle();
    expect(Pref.recommendationRules.minSeconds, 30);
    expect(Pref.recommendationRules.minViews, 200);

    final recent = find.widgetWithText(TextFormField, '最近发布');
    await Scrollable.ensureVisible(tester.element(recent), alignment: .8);
    await tester.pumpAndSettle();
    await tester.showKeyboard(recent);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 220 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getCenter(recent).dy, lessThan(380));

    tester.view.resetViewInsets();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    final add = find.text('新增').first;
    await Scrollable.ensureVisible(tester.element(add), alignment: .4);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, '标题关键词'),
      '样片',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '备注（选填）'),
      '测试备注',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(Pref.recommendationRules.titles, ['样片']);
    expect(Pref.recommendationRules.ruleNotes['titles'], {'样片': '测试备注'});
    expect(find.text('测试备注'), findsOneWidget);
    final remove = find.byTooltip('删除规则');
    await Scrollable.ensureVisible(tester.element(remove), alignment: .4);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(Pref.recommendationRules.titles, isEmpty);
    expect(Pref.recommendationRules.ruleNotes['titles'], isEmpty);

    final followed = find.text('保留已关注用户的推荐');
    await Scrollable.ensureVisible(tester.element(followed), alignment: .4);
    await tester.tap(followed);
    await tester.pumpAndSettle();
    expect(Pref.recommendationRules.exemptFollowed, isFalse);
  });
}
