import 'dart:async';

import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/grouped_setting_list.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

class SetDisplayMode extends StatefulWidget {
  const SetDisplayMode({super.key});

  @override
  State<SetDisplayMode> createState() => _SetDisplayModeState();
}

class _SetDisplayModeState extends State<SetDisplayMode> {
  List<DisplayMode> modes = <DisplayMode>[];
  DisplayMode? active;
  DisplayMode? preferred;

  Box setting = GStorage.setting;

  @override
  void initState() {
    super.initState();
    init();
  }

  // 获取所有的mode
  Future<void> fetchAll() async {
    preferred = await FlutterDisplayMode.preferred;
    active = await FlutterDisplayMode.active;
    setting.put(SettingBoxKey.displayMode, preferred.toString());
    if (mounted) {
      setState(() {});
    }
  }

  // 初始化mode/手动设置
  Future<void> init() async {
    try {
      modes = await FlutterDisplayMode.supported;
    } on PlatformException catch (e) {
      if (kDebugMode) debugPrint(e.toString());
    }

    final value = setting.get(SettingBoxKey.displayMode);
    if (value != null) {
      preferred = modes.firstWhereOrNull((e) => e.toString() == value);
    }

    preferred ??= DisplayMode.auto;

    FlutterDisplayMode.setPreferredMode(preferred!).whenComplete(() {
      Timer(const Duration(milliseconds: 100), fetchAll);
    });
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.viewPaddingOf(context);
    return MxProgressiveScaffold(
      title: const Text('屏幕帧率设置'),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          safe.left + WeekoStyle.pageInset,
          MxProgressiveScaffold.topInsetOf(context) + 8,
          safe.right + WeekoStyle.pageInset,
          safe.bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: 12,
          children: [
            mxSettingTarget(
              mxSettingRouteTarget(context),
              'displayModeSetting:设置',
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '没有生效？重启app试试',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: ColorScheme.of(context).onSurfaceVariant,
                  ),
                ),
              ),
            ),
            if (modes.isNotEmpty)
              WeekoSection(
                title: '可用刷新率',
                child: RadioGroup(
                  onChanged: (newMode) {
                    FlutterDisplayMode.setPreferredMode(newMode!).whenComplete(
                      () => Timer(const Duration(milliseconds: 100), fetchAll),
                    );
                  },
                  groupValue: preferred,
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      for (final mode in modes)
                        RadioListTile<DisplayMode>(
                          contentPadding: WeekoStyle.rowPadding,
                          value: mode,
                          title: mode == DisplayMode.auto
                              ? const Text('自动')
                              : Text('$mode${mode == active ? '  [系统]' : ''}'),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
