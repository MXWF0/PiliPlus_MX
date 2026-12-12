import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/grouped_setting_list.dart';
import 'package:PiliPlus/mx/setting/setting_layout_config.dart';
import 'package:material_ui/material_ui.dart';

class CommonSetting extends StatefulWidget {
  const CommonSetting({
    super.key,
    required this.settingType,
    this.showAppBar = true,
    this.highlightKey,
  });

  final bool showAppBar;
  final SettingType settingType;
  final String? highlightKey;

  @override
  State<CommonSetting> createState() => _CommonSettingState();
}

class _CommonSettingState extends State<CommonSetting> {
  late var _groups = groupSettings(
    widget.settingType,
    widget.settingType.settings,
  );

  @override
  void didUpdateWidget(CommonSetting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settingType != oldWidget.settingType) {
      _groups = groupSettings(widget.settingType, widget.settingType.settings);
    }
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.viewPaddingOf(context);
    final type = widget.settingType;
    final showAppBar = widget.showAppBar;
    Widget body = MxGroupedSettingList(
      key: ValueKey(type),
      type: type,
      groups: _groups,
      highlightKey: widget.highlightKey,
      padding: EdgeInsets.fromLTRB(
        WeekoStyle.pageInset + (showAppBar ? safe.left : 0),
        (showAppBar ? MxProgressiveScaffold.topInsetOf(context) : 0) + 8,
        WeekoStyle.pageInset + (showAppBar ? safe.right : 0),
        safe.bottom + 24,
      ),
    );
    if (type == .recommendSetting) {
      body = Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: body,
      );
    }
    if (!showAppBar) {
      return Material(child: body);
    }
    return MxProgressiveScaffold(
      title: Text(type.title),
      body: body,
    );
  }
}
