import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/grouped_setting_list.dart';
import 'package:PiliPlus/mx/setting/setting_layout_config.dart';
import 'package:PiliPlus/mx/setting/setting_search_index.dart';
import 'package:PiliPlus/pages/about/view.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/pages/setting/pages/fullscreen_sc.dart';
import 'package:PiliPlus/pages/webdav/view.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

Widget buildSettingSection(
  SettingType type, {
  bool showAppBar = true,
  String? highlightKey,
}) => switch (type) {
  .webdavSetting => WebDavSettingPage(
    showAppBar: showAppBar,
    highlightKey: highlightKey,
  ),
  .about => AboutPage(showAppBar: showAppBar, highlightKey: highlightKey),
  _ => CommonSetting(
    settingType: type,
    showAppBar: showAppBar,
    highlightKey: highlightKey,
  ),
};

void openSettingSection(SettingType type, {String? highlightKey}) {
  Get.to<void>(
    () => buildSettingSection(type, highlightKey: highlightKey),
    routeName: '/setting/${type.name}',
  );
}

void openSettingResult(MxSettingSearchEntry entry) {
  if (entry.route case final route?) {
    if (route == '/FullScreenSc') {
      Get.to<void>(
        () => const FullScreenSc(),
        routeName: route,
        arguments: entry.key,
      );
    } else {
      Get.toNamed<void>(route, arguments: entry.key);
    }
  } else {
    openSettingSection(entry.type, highlightKey: entry.key);
  }
}

typedef _Shortcut = (SettingType, String, String, IconData);

const _shortcuts = <_Shortcut>[
  (.styleSetting, 'styleSetting:主题模式', '主题配色', Icons.palette_outlined),
  (.styleSetting, 'styleSetting:自定义背景', '自定义背景', Icons.wallpaper_outlined),
  (.videoSetting, 'videoSetting:默认画质', '默认画质', Icons.high_quality_outlined),
  (.playSetting, 'playSetting:倍速设置', '倍速设置', Icons.speed_outlined),
  (
    .extraSetting,
    SettingBoxKey.enableSponsorBlock,
    '空降助手',
    Icons.shield_outlined,
  ),
  (.about, clearCacheKey, '清除缓存', Icons.cleaning_services_outlined),
];

class MxSettingShortcuts extends StatefulWidget {
  const MxSettingShortcuts({super.key, required this.onOpen});

  final void Function(SettingType type, String key) onOpen;

  @override
  State<MxSettingShortcuts> createState() => _MxSettingShortcutsState();
}

class _MxSettingShortcutsState extends State<MxSettingShortcuts> {
  late final _changes = GStorage.localCache.watch(
    key: LocalCacheKey.settingUsage,
  );
  late final _entries = {
    for (final entry in MxSettingSearchIndex({
      for (final type in settingLayout.keys) type: type.settings,
    }).entries)
      if (entry.accountAction == null) entry.key: entry,
  };

  Iterable<_Shortcut> _ranked() sync* {
    final recent = MxSettingUsage.recent;
    final counts = <String, int>{};
    for (final id in recent) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final ids = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0
            ? byCount
            : recent.indexOf(a).compareTo(recent.indexOf(b));
      });
    final defaults = {for (final shortcut in _shortcuts) shortcut.$2: shortcut};
    for (final id in ids) {
      if (defaults.remove(id) case final shortcut?) {
        yield shortcut;
      } else if (_entries[id] case final entry?) {
        final leading = entry.model?.leading;
        yield (
          entry.type,
          id,
          entry.title,
          leading is Icon && leading.icon != null ? leading.icon! : Icons.tune,
        );
      }
    }
    yield* defaults.values;
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _changes,
    builder: (context, _) => _grid(),
  );

  Widget _grid() => LayoutBuilder(
    builder: (context, constraints) {
      const labelSize = 13.0;
      final columns =
          constraints.maxWidth >= 336 &&
              MediaQuery.textScalerOf(context).scale(labelSize) <= 16
          ? 3
          : 2;
      final side = (constraints.maxWidth - (columns - 1) * 8) / columns;
      final colors = ColorScheme.of(context);
      return Column(
        crossAxisAlignment: .start,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12),
            child: Semantics(
              header: true,
              child: Text(
                '常用设置',
                style: WeekoStyle.sectionTitle(context),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (type, key, label, icon) in _ranked().take(
                _shortcuts.length,
              ))
                SizedBox(
                  width: side,
                  child: WeekoCard(
                    radius: WeekoStyle.smallCardRadius,
                    child: InkWell(
                      onTap: () {
                        final entry = _entries[key];
                        if (entry != null && entry.route != null) {
                          openSettingResult(entry);
                        } else {
                          widget.onOpen(type, key);
                        }
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: WeekoStyle.minActionHeight,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Row(
                            spacing: 6,
                            children: [
                              ExcludeSemantics(
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: .circle,
                                    color: WeekoStyle.accentFill(colors),
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 16,
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 2,
                                  overflow: .ellipsis,
                                  style: Theme.of(context).textTheme.labelLarge!
                                      .copyWith(fontSize: labelSize),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}
