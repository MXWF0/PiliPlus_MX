import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_insets_safe_area.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/grouped_setting_list.dart';
import 'package:PiliPlus/pages/webdav/webdav.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:material_ui/material_ui.dart';

class WebDavSettingPage extends StatefulWidget {
  const WebDavSettingPage({
    super.key,
    this.showAppBar = true,
    this.highlightKey,
  });

  final bool showAppBar;
  final String? highlightKey;

  @override
  State<WebDavSettingPage> createState() => _WebDavSettingPageState();
}

class _WebDavSettingPageState extends State<WebDavSettingPage> {
  final _uriCtr = TextEditingController(text: Pref.webdavUri);
  final _usernameCtr = TextEditingController(text: Pref.webdavUsername);
  final _passwordCtr = TextEditingController(text: Pref.webdavPassword);
  final _directoryCtr = TextEditingController(text: Pref.webdavDirectory);
  bool _obscureText = true;

  @override
  void dispose() {
    _uriCtr.dispose();
    _usernameCtr.dispose();
    _passwordCtr.dispose();
    _directoryCtr.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showAppBar = widget.showAppBar;
    final padding = MediaQuery.viewPaddingOf(context);
    final body = ViewInsetsSafeArea(
      child: MxSettingLocationList(
        highlightKey: widget.highlightKey,
        padding: padding.copyWith(
          top:
              WeekoStyle.pageInset +
              (showAppBar ? MxProgressiveScaffold.topInsetOf(context) : 0),
          left: WeekoStyle.pageInset + (showAppBar ? padding.left : 0),
          right: WeekoStyle.pageInset + (showAppBar ? padding.right : 0),
          bottom: padding.bottom + 100,
        ),
        children: [
          WeekoSection(
            title: '服务器配置',
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                spacing: 12,
                children: [
                  mxSettingTarget(
                    widget.highlightKey,
                    'webdavSetting:地址',
                    TextField(
                      controller: _uriCtr,
                      decoration: WeekoStyle.field(context, '地址'),
                    ),
                  ),
                  TextField(
                    controller: _usernameCtr,
                    decoration: WeekoStyle.field(context, '用户'),
                  ),
                  TextField(
                    controller: _passwordCtr,
                    autofillHints: const [AutofillHints.password],
                    decoration: WeekoStyle.field(
                      context,
                      '密码',
                      suffixIcon: IconButton(
                        tooltip: _obscureText ? '显示密码' : '隐藏密码',
                        onPressed: () =>
                            setState(() => _obscureText = !_obscureText),
                        icon: _obscureText
                            ? const Icon(Icons.visibility)
                            : const Icon(Icons.visibility_off),
                      ),
                    ),
                    obscureText: _obscureText,
                  ),
                  TextField(
                    controller: _directoryCtr,
                    decoration: WeekoStyle.field(context, '路径'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: WeekoStyle.sectionSpacing),
          WeekoSection(
            title: '同步操作',
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: mxSettingTarget(
                      widget.highlightKey,
                      'webdavSetting:备份设置',
                      TextButton(
                        style: WeekoStyle.actionStyle(context, filled: true),
                        onPressed: WebDav().backup,
                        child: const Text('备份设置'),
                      ),
                    ),
                  ),
                  Expanded(
                    child: mxSettingTarget(
                      widget.highlightKey,
                      'webdavSetting:恢复设置',
                      TextButton(
                        style: WeekoStyle.actionStyle(context, filled: true),
                        onPressed: WebDav().restore,
                        child: const Text('恢复设置'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    final fab = Padding(
      padding: .only(
        right: kFloatingActionButtonMargin + (showAppBar ? padding.right : 0),
        bottom: kFloatingActionButtonMargin + padding.bottom,
      ),
      child: ViewInsetsSafeArea(
        child: MxCircleIsland(
          size: 56,
          haptic: false,
          tooltip: '保存 WebDAV 设置',
          icon: const Icon(Icons.save),
          onPressed: () async {
            await GStorage.setting.putAll({
              SettingBoxKey.webdavUri: _uriCtr.text,
              SettingBoxKey.webdavUsername: _usernameCtr.text,
              SettingBoxKey.webdavPassword: _passwordCtr.text,
              SettingBoxKey.webdavDirectory: _directoryCtr.text,
            });
            if (_uriCtr.text.isEmpty) {
              return;
            }
            try {
              final res = await WebDav().init();
              if (res.first) {
                SmartDialog.showToast('配置成功');
              } else {
                SmartDialog.showToast('配置失败: ${res.second}');
              }
            } catch (e) {
              SmartDialog.showToast('配置失败: ${e.toString()}');
              return;
            }
          },
        ),
      ),
    );
    if (showAppBar) {
      return MxProgressiveScaffold(
        title: const Text('WebDAV 设置'),
        fab: fab,
        body: body,
      );
    }
    return SimpleScaffold(
      fab: fab,
      body: body,
    );
  }
}
