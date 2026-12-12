import 'package:PiliPlus/common/widgets/loading_widget/loading_widget.dart';
import 'package:PiliPlus/grpc/bilibili/app/im/v1.pb.dart'
    show IMSettingType, Setting;
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/pages/whisper_block/view.dart';
import 'package:PiliPlus/pages/whisper_settings/controller.dart';
import 'package:PiliPlus/pages/whisper_settings/widgets/item.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:protobuf/protobuf.dart' show PbMap;

class WhisperSettingsPage extends StatefulWidget {
  const WhisperSettingsPage({
    super.key,
    required this.imSettingType,
    this.onUpdate,
  });

  final IMSettingType imSettingType;
  final ValueChanged<Map<int, Setting>>? onUpdate;

  @override
  State<WhisperSettingsPage> createState() => _WhisperSettingsPageState();
}

class _WhisperSettingsPageState extends State<WhisperSettingsPage> {
  late final WhisperSettingsController _controller;
  @override
  void initState() {
    super.initState();
    _controller = Get.put(
      WhisperSettingsController(imSettingType: widget.imSettingType),
      tag: widget.imSettingType.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return MxProgressiveScaffold(
      title: Obx(() => Text(_controller.title.value)),
      body: Obx(
        () => _buildBody(context, theme, _controller.loadingState.value),
      ),
    );
  }

  Future<bool> onSet(
    int key,
    Setting item,
  ) async {
    final settings = {key: item};
    final res = await _controller.onSet(settings);
    if (res) {
      widget.onUpdate?.call(settings);
    }
    return res;
  }

  void onRedirect(
    ThemeData theme,
    int key,
    Setting item,
  ) {
    if (item.redirect.settingPage.hasParentSettingType()) {
      Get.to(
        WhisperSettingsPage(
          imSettingType: item.redirect.settingPage.parentSettingType,
          onUpdate: (value) {
            _controller.loadingState
              ..value.data[key]?.redirect.settingPage.subSettings.addAll(value)
              ..refresh();
          },
        ),
        preventDuplicates: false,
      );
    } else if (item.redirect.hasWindowSelect()) {
      final options = item.redirect.windowSelect.item;
      showWeekoActionSheet<void>(
        context,
        title: item.redirect.title,
        groups: [
          WeekoActionGroup(
            items: [
              for (final option in options)
                WeekoActionItem(
                  title: option.text,
                  trailing: option.selected
                      ? Icon(Icons.check, color: theme.colorScheme.primary)
                      : null,
                  onTap: () async {
                    if (option.selected) return;
                    final previous = options
                        .where((e) => e.selected)
                        .firstOrNull;
                    final previousSummary = item.redirect.selectedSummary;
                    previous?.selected = false;
                    option.selected = true;
                    item.redirect.selectedSummary = option.text;
                    _controller.loadingState.refresh();
                    if (!await onSet(key, item)) {
                      option.selected = false;
                      previous?.selected = true;
                      item.redirect.selectedSummary = previousSummary;
                      _controller.loadingState.refresh();
                    }
                  },
                ),
            ],
          ),
        ],
      );
    } else if (item.redirect.otherPage.hasUrl()) {
      if (item.redirect.title == '黑名单') {
        Get.toNamed('/blackListPage');
      } else if (item.redirect.otherPage.url.startsWith('http')) {
        Get.toNamed(
          '/webview',
          parameters: {'url': item.redirect.otherPage.url},
        );
      } else {
        SmartDialog.showToast(item.redirect.otherPage.url);
      }
    } else if (item.redirect.settingPage.hasUrl()) {
      if (item.redirect.title == '消息屏蔽词') {
        Get.to(const WhisperBlockPage());
      } else if (item.redirect.settingPage.url.startsWith('http')) {
        Get.toNamed(
          '/webview',
          parameters: {'url': item.redirect.settingPage.url},
        );
      } else {
        SmartDialog.showToast(item.redirect.settingPage.url);
      }
    }
  }

  Widget _buildBody(
    BuildContext context,
    ThemeData theme,
    LoadingState<PbMap<int, Setting>> loadingState,
  ) {
    switch (loadingState) {
      case Loading():
        return m3eLoading;
      case Success<PbMap<int, Setting>>(:final response):
        final divider = Divider(
          height: 1,
          color: theme.colorScheme.outline.withValues(alpha: 0.1),
        );
        final keys = response.keys.toList()..sort();
        return ListView(
          padding: EdgeInsets.fromLTRB(
            WeekoStyle.pageInset,
            MxProgressiveScaffold.topInsetOf(context) + 8,
            WeekoStyle.pageInset,
            MediaQuery.viewPaddingOf(context).bottom + 24,
          ),
          children: [
            WeekoCard(
              child: Column(
                children: [
                  for (final (index, key) in keys.indexed) ...[
                    if (index > 0) divider,
                    ImSettingsItem(
                      item: response[key]!,
                      onSet: () => onSet(key, response[key]!),
                      onRedirect: () => onRedirect(theme, key, response[key]!),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      case Error(:final errMsg):
        return scrollErrorWidget(
          errMsg: errMsg,
          onReload: _controller.onReload,
        );
    }
  }
}
