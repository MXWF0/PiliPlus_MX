import 'dart:convert';
import 'dart:math';

import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/models/model_video.dart';
import 'package:PiliPlus/utils/storage_key.dart';

class RecommendationRules {
  const RecommendationRules({
    this.showShortcut = false,
    this.warnWhenStrict = true,
    this.exemptFollowed = true,
    this.hidePortrait = false,
    this.minViews = 0,
    this.minLikes = 0,
    this.minLikeRatio = 0,
    this.minSeconds = 0,
    this.maxAgeDays = 0,
    this.titles = const [],
    this.zones = const [],
    this.uploaders = const [],
    this.ruleNotes = const {},
    this.applyToRelated = true,
  });

  factory RecommendationRules.fromSettings(Object? Function(String) read) {
    final stored = read(SettingBoxKey.personalRecommendationRules);
    final personal = RecommendationRules.decode(stored);
    // The unified editor always saves zones. Older backups still use split keys.
    if (stored is Map && stored.containsKey('zones')) return personal;

    T legacy<T extends Object>(String key, T fallback) {
      final value = read(key);
      if (value == null) return fallback;
      if (value is T) return value;
      throw FormatException('推荐筛选设置中的 $key 格式无效');
    }

    String? legacyPattern(String key) {
      final value = legacy(key, '');
      if (value.isEmpty) return null;
      final line = value.replaceAll('\r', r'\r').replaceAll('\n', r'\n');
      return '/$line/';
    }

    return RecommendationRules.decode({
      ...personal.encode(),
      'exemptFollowed':
          personal.exemptFollowed &&
          legacy(SettingBoxKey.exemptFilterForFollowed, true),
      'minViews': max(
        personal.minViews,
        legacy(SettingBoxKey.minPlayForRcmd, 0),
      ),
      'minSeconds': max(
        personal.minSeconds,
        legacy(SettingBoxKey.minDurationForRcmd, 0),
      ),
      'minLikeRatio': legacy(SettingBoxKey.minLikeRatioForRecommend, 0),
      'titles': {
        ...personal.titles,
        ?legacyPattern(SettingBoxKey.banWordForRecommend),
      }.toList(),
      'zones': [?legacyPattern(SettingBoxKey.banWordForZone)],
      'applyToRelated': legacy(SettingBoxKey.applyFilterToRelatedVideos, true),
    });
  }

  factory RecommendationRules.decode(Object? stored) {
    final values = switch (stored) {
      null => const {},
      final Map map => map,
      _ => throw const FormatException('推荐筛选设置格式无效'),
    };
    T read<T>(String key, T fallback) {
      final value = values[key] ?? fallback;
      if (value is T) return value;
      throw const FormatException('推荐筛选设置格式无效');
    }

    List<String> lines(String key) {
      final value = read<List>(key, const []);
      if (value.any((line) => line is! String)) {
        throw const FormatException('推荐筛选规则须为文本');
      }
      return value.cast<String>();
    }

    int number(String key, {int minimum = 1, int maximum = 9999999999}) {
      final value = read(key, 0);
      if (value != 0 && (value < minimum || value > maximum)) {
        throw const FormatException('推荐筛选数值超出范围');
      }
      return value;
    }

    final titles = lines('titles');
    final zones = lines('zones');
    validatePatterns(titles);
    validatePatterns(zones);
    final notes = read<Map>('ruleNotes', const {});
    final ruleNotes = <String, Map<String, String>>{};
    for (final entry in notes.entries) {
      final key = entry.key;
      final value = entry.value;
      if (key is! String ||
          value is! Map ||
          value.entries.any(
            (note) => note.key is! String || note.value is! String,
          )) {
        throw const FormatException('排除规则备注须为文本');
      }
      ruleNotes[key] = Map<String, String>.from(value);
    }
    return RecommendationRules(
      showShortcut: read('showShortcut', false),
      warnWhenStrict: read('warnWhenStrict', true),
      exemptFollowed: read('exemptFollowed', true),
      hidePortrait: read('hidePortrait', false),
      minViews: number('minViews'),
      minLikes: number('minLikes'),
      minLikeRatio: number('minLikeRatio'),
      minSeconds: number('minSeconds'),
      maxAgeDays: number('maxAgeDays', minimum: 7, maximum: 36500),
      titles: titles,
      zones: zones,
      uploaders: lines('uploaders'),
      ruleNotes: ruleNotes,
      applyToRelated: read('applyToRelated', true),
    );
  }

  final bool showShortcut, warnWhenStrict, exemptFollowed, hidePortrait;
  final bool applyToRelated;
  final int minViews, minLikes, minLikeRatio, minSeconds, maxAgeDays;
  final List<String> titles, zones, uploaders;
  final Map<String, Map<String, String>> ruleNotes;

  Map<String, Object> _conditions() => {
    'exemptFollowed': exemptFollowed,
    'hidePortrait': hidePortrait,
    'minViews': minViews,
    'minLikes': minLikes,
    'minLikeRatio': minLikeRatio,
    'minSeconds': minSeconds,
    'maxAgeDays': maxAgeDays,
    'titles': titles,
    'zones': zones,
    'uploaders': uploaders,
  };

  String get signature => jsonEncode(_conditions());

  Map<String, Object> encode() => {
    ..._conditions(),
    'showShortcut': showShortcut,
    'warnWhenStrict': warnWhenStrict,
    'applyToRelated': applyToRelated,
    'ruleNotes': ruleNotes,
  };

  static bool _isPattern(String rule) =>
      rule.length >= 2 && rule.startsWith('/') && rule.endsWith('/');

  static RegExp _pattern(String rule) => RegExp(
    _isPattern(rule) ? rule.substring(1, rule.length - 1) : RegExp.escape(rule),
    caseSensitive: false,
  );

  static void validatePatterns(List<String> rules) {
    for (var index = 0; index < rules.length; index++) {
      final rule = rules[index];
      if (rule.isEmpty || rule == '//') {
        throw FormatException('第 ${index + 1} 条规则不能为空');
      }
      if (_isPattern(rule)) {
        try {
          _pattern(rule);
        } on FormatException {
          throw FormatException('第 ${index + 1} 条规则的正则格式有误');
        }
      }
    }
  }
}

class PersonalRecommendationFilter {
  PersonalRecommendationFilter(
    this.rules, {
    required this.app,
    required DateTime now,
  }) : _titles = rules.titles.map(RecommendationRules._pattern).toList(),
       _zones = rules.zones.map(RecommendationRules._pattern).toList(),
       _uploaders = rules.uploaders.map((rule) => rule.toLowerCase()).toSet(),
       _oldest = rules.maxAgeDays == 0
           ? 0
           : now
                     .subtract(Duration(days: rules.maxAgeDays))
                     .millisecondsSinceEpoch ~/
                 1000;

  final RecommendationRules rules;
  final bool app;
  final List<RegExp> _titles;
  final List<RegExp> _zones;
  final Set<String> _uploaders;
  final int _oldest;

  bool blocks(BaseRcmdVideoItemModel video) {
    if (rules.exemptFollowed && video.isFollowed) return false;
    final likes = video.stat.like;
    final published = video.pubdate;
    return _blocksShared(video) ||
        (app
            ? (rules.hidePortrait && video.isPortrait) ||
                  _blocksZone(video.recommendationZone)
            : (likes != null && likes >= 0 && likes < rules.minLikes) ||
                  (published != null &&
                      published > 0 &&
                      published < _oldest)) ||
        _uploaders.contains(video.owner.mid?.toString()) ||
        _uploaders.contains(video.owner.name?.toLowerCase());
  }

  bool blocksHotAndRank({
    required String title,
    required int? views,
    required int? likes,
    required String? zone,
  }) =>
      _blocksTitle(title) ||
      _blocksPopularity(views, likes) ||
      _blocksZone(zone);

  bool blocksRelated(BaseVideoItemModel video) =>
      rules.applyToRelated && _blocksShared(video);

  bool _blocksShared(BaseVideoItemModel video) =>
      (video.duration > 0 && video.duration < rules.minSeconds) ||
      _blocksPopularity(video.stat.view, video.stat.like) ||
      _blocksTitle(video.title);

  bool _blocksPopularity(int? views, int? likes) =>
      views != null &&
      views >= 0 &&
      (views < rules.minViews ||
          (likes != null &&
              likes >= 0 &&
              likes * 100 < rules.minLikeRatio * views));

  bool _blocksTitle(String title) =>
      _titles.any((pattern) => pattern.hasMatch(title));

  bool _blocksZone(String? zone) =>
      zone != null && _zones.any((pattern) => pattern.hasMatch(zone));
}
