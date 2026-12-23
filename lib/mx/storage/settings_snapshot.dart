import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/mx/display/display_options.dart';
import 'package:PiliPlus/mx/feeds/recommendation_rules.dart';

const localSettingsKeys = {
  SettingBoxKey.webdavUri,
  SettingBoxKey.webdavUsername,
  SettingBoxKey.webdavPassword,
  SettingBoxKey.webdavDirectory,
  SettingBoxKey.watchStatsEnabled,
  SettingBoxKey.showWatchStats,
  SettingBoxKey.blockUserID,
  SettingBoxKey.buvid,
  SettingBoxKey.downloadPath,
  SettingBoxKey.imageSavePath,
  SettingBoxKey.badCertificateCallback,
};

Map<String, dynamic> readSettingsBox(Object? value, String name) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw FormatException('设置备份中的 $name 必须是 JSON 对象');
  }
  if (name == 'setting') {
    RecommendationRules.fromSettings((key) => value[key]);
    for (final entry in value.entries) {
      final valid = switch (entry.key) {
        SettingBoxKey.homeRefreshCount => switch (entry.value) {
          final int count => count >= 0 && count <= 40 && count.isEven,
          _ => false,
        },
        SettingBoxKey.legacyHomeVideoMenuActions ||
        SettingBoxKey.homeVideoMenuActions => switch (entry.value) {
          null => true,
          final List names => names.every((name) => name is String),
          _ => false,
        },
        SettingBoxKey.liquidGlass ||
        SettingBoxKey.hideBvid ||
        SettingBoxKey.hideAvid ||
        SettingBoxKey.nextEpisodePrefetch ||
        SettingBoxKey.anonymousSearch ||
        SettingBoxKey.watchLaterVideoTouch ||
        SettingBoxKey.autoLiveCatchUp ||
        SettingBoxKey.adaptiveVideoRefresh => entry.value is bool,
        SettingBoxKey.fullscreenControlPositions => switch (entry.value) {
          final Map positions => positions.entries.every(
            (entry) => entry.key is String && entry.value is String,
          ),
          _ => false,
        },
        SettingBoxKey.danmakuVariantRules => switch (entry.value) {
          final List rules => rules.every((rule) => rule is String),
          _ => false,
        },
        SettingBoxKey.hdrPreset => switch (entry.value) {
          final int index => index >= 0 && index < HdrPreset.values.length,
          _ => false,
        },
        _ => true,
      };
      if (!valid) throw FormatException('设置备份中的 ${entry.key} 值无效');
    }
  }
  return Map<String, dynamic>.from(value);
}
