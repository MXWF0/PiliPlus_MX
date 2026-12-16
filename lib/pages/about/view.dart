import 'dart:async';
import 'dart:io';

import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/grouped_setting_list.dart';
import 'package:PiliPlus/mx/setting/setting_search_index.dart';
import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/common/widgets/dialog/export_import.dart';
import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/pages/mall/cache_storage.dart';
import 'package:PiliPlus/services/logger.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart';
import 'package:PiliPlus/utils/app_scheme.dart';
import 'package:PiliPlus/utils/cache_manager.dart';
import 'package:PiliPlus/utils/date_utils.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/update.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class AboutPage extends StatefulWidget {
  const AboutPage({super.key, this.showAppBar = true, this.highlightKey});

  final bool showAppBar;
  final String? highlightKey;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  final currentVersion =
      '${BuildConfig.versionName}+${BuildConfig.versionCode}';
  RxString cacheSize = ''.obs;

  late int _pressCount = 0;
  bool _logoPressed = false;

  @override
  void initState() {
    super.initState();
    getCacheSize();
  }

  @override
  void dispose() {
    cacheSize.close();
    super.dispose();
  }

  void getCacheSize() {
    cacheSize.value = CacheManager.loadApplicationCache().formatSize;
  }

  void _showDialog() => showDialog(
    context: context,
    builder: (context) => AlertDialog(
      constraints: Style.dialogFixedConstraints,
      content: TextField(
        autofocus: true,
        onSubmitted: (value) {
          Get.back();
          if (value.isNotEmpty) {
            PiliScheme.routePushFromUrl(value);
          }
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const style = TextStyle(fontSize: 15);
    final outline = theme.colorScheme.onSurfaceVariant;
    final subTitleStyle = TextStyle(fontSize: 13, color: outline);
    final showAppBar = widget.showAppBar;
    final padding = MediaQuery.viewPaddingOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Widget section(String title, List<Widget> rows) => WeekoSection(
      title: title,
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          for (final row in rows)
            if (row.key case ValueKey<String>(:final value))
              mxSettingTarget(widget.highlightKey, value, row)
            else
              row,
        ],
      ),
    );
    final list = MxSettingLocationList(
      highlightKey: widget.highlightKey,
      padding: EdgeInsets.only(
        left: WeekoStyle.pageInset + (showAppBar ? padding.left : 0),
        right: WeekoStyle.pageInset + (showAppBar ? padding.right : 0),
        top: 8 + (showAppBar ? MxProgressiveScaffold.topInsetOf(context) : 0),
        bottom: padding.bottom + WeekoStyle.sectionSpacing,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Center(
            child: Column(
              spacing: 6,
              children: [
                GestureDetector(
                  onTapDown: reduceMotion
                      ? null
                      : (_) => setState(() => _logoPressed = true),
                  onTapUp: reduceMotion
                      ? null
                      : (_) => setState(() => _logoPressed = false),
                  onTapCancel: reduceMotion
                      ? null
                      : () => setState(() => _logoPressed = false),
                  onTap: () {
                    if (++_pressCount == 5) {
                      _pressCount = 0;
                      _showDialog();
                    }
                  },
                  onSecondaryTap: PlatformUtils.isDesktop ? _showDialog : null,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        radius: .5,
                        colors: [
                          theme.colorScheme.primary.withValues(alpha: .22),
                          theme.colorScheme.primary.withValues(alpha: 0),
                        ],
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: 164,
                      child: Center(
                        child: AnimatedScale(
                          scale: !reduceMotion && _logoPressed ? .95 : 1,
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          child: Image.asset(
                            Assets.logo,
                            width: 150,
                            height: 150,
                            excludeFromSemantics: true,
                            cacheWidth: 150.cacheSize(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Text(
                  'PiliPlus_MX',
                  textAlign: .center,
                  style: theme.textTheme.titleLarge,
                ),
                Row(
                  mainAxisAlignment: .center,
                  spacing: 4,
                  children: [
                    Flexible(
                      child: Text(
                        '使用Flutter开发的B站第三方客户端',
                        textAlign: .center,
                        style: subTitleStyle,
                        semanticsLabel: '与你一起，发现不一样的世界',
                      ),
                    ),
                    Icon(
                      Icons.accessibility_new,
                      semanticLabel: '无障碍适配',
                      size: 18,
                      color: outline,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: WeekoStyle.sectionSpacing),
        section('版本信息', [
          ListTile(
            onLongPress: () => Utils.copyText(currentVersion),
            onSecondaryTap: PlatformUtils.isMobile
                ? null
                : () => Utils.copyText(currentVersion),
            title: const Text('当前版本'),
            trailing: Text(
              currentVersion,
              style: subTitleStyle,
            ),
          ),
          ListTile(
            key: const ValueKey('about:检查 MX 版更新'),
            title: const Text('检查 MX 版更新'),
            onTap: () => Update.checkUpdate(false),
          ),
          ListTile(
            key: const ValueKey('about:查看原版发布'),
            title: const Text('查看原版发布'),
            onTap: () =>
                PageUtils.launchURL('${Constants.sourceCodeUrl}/releases'),
          ),
          ListTile(
            title: Text(
              '''
Build Time: ${DateFormatUtils.format(BuildConfig.buildTime, format: DateFormatUtils.longFormatDs)}
Commit Hash: ${BuildConfig.commitHash}''',
              style: const TextStyle(fontSize: 14),
            ),
            onTap: () => PageUtils.launchURL(
              '${Constants.mxSourceCodeUrl}/commit/${BuildConfig.commitHash}',
            ),
            onLongPress: () => Utils.copyText(BuildConfig.commitHash),
            onSecondaryTap: PlatformUtils.isMobile
                ? null
                : () => Utils.copyText(BuildConfig.commitHash),
          ),
        ]),
        const SizedBox(height: WeekoStyle.sectionSpacing),
        section('维护工具', [
          ListTile(
            onTap: () => PageUtils.launchURL(Constants.sourceCodeUrl),
            title: const Text('Source Code'),
            subtitle: Text(Constants.sourceCodeUrl, style: subTitleStyle),
          ),
          if (Platform.isAndroid)
            ListTile(
              onTap: AndroidHelper.openLinkVerifySettings,
              title: const Text('打开受支持的链接'),
              trailing: Icon(Icons.arrow_forward, size: 16, color: outline),
            ),
          ListTile(
            onTap: () =>
                PageUtils.launchURL('${Constants.sourceCodeUrl}/issues'),
            title: const Text('问题反馈'),
            trailing: Icon(Icons.arrow_forward, size: 16, color: outline),
          ),
          ListTile(
            key: const ValueKey('about:错误日志'),
            onTap: () => Get.toNamed('/logs'),
            onLongPress: LoggerUtils.clearLogs,
            onSecondaryTap: PlatformUtils.isMobile
                ? null
                : LoggerUtils.clearLogs,
            title: const Text('错误日志'),
            subtitle: Text('长按清除日志', style: subTitleStyle),
            trailing: Icon(Icons.arrow_forward, size: 16, color: outline),
          ),
          ListTile(
            key: const ValueKey(clearCacheKey),
            onTap: () {
              if (cacheSize.value.isNotEmpty) {
                showConfirmDialog(
                  context: context,
                  title: const Text('提示'),
                  content: const Text('将清理图片缓存，近期使用中的图片会暂时保留。确认清理？'),
                  onConfirm: () async {
                    SmartDialog.showLoading(msg: '正在清除...');
                    try {
                      await CacheManager.clearLibraryCache();
                      SmartDialog.showToast('清除成功');
                    } catch (err) {
                      SmartDialog.showToast(err.toString());
                    } finally {
                      SmartDialog.dismiss();
                    }
                    getCacheSize();
                  },
                );
              }
            },
            title: const Text('清除缓存'),
            subtitle: Obx(
              () => Text(
                '图片缓存 ${cacheSize.value}',
                style: subTitleStyle,
              ),
            ),
          ),
          if (Platform.isAndroid)
            ListTile(
              key: const ValueKey('about:清理旧商城静态缓存'),
              onTap: () => showConfirmDialog(
                context: context,
                title: const Text('清理旧商城静态缓存'),
                content: const Text('清理旧商城域的公开脚本、样式和字体缓存。'),
                onConfirm: () async {
                  SmartDialog.showLoading(msg: '正在清理...');
                  try {
                    final removed = await clearLegacyMallStaticCache();
                    SmartDialog.showToast('已清理 $removed 项静态资源');
                  } catch (error) {
                    SmartDialog.showToast(error.toString());
                  } finally {
                    SmartDialog.dismiss();
                  }
                },
              ),
              title: const Text('清理旧商城静态缓存'),
              trailing: Icon(Icons.arrow_forward, size: 16, color: outline),
            ),
        ]),
        const SizedBox(height: WeekoStyle.sectionSpacing),
        section('备份与恢复', [
          ListTile(
            key: const ValueKey('about:导入/导出登录信息'),
            title: const Text('导入/导出登录信息'),
            onTap: () => showImportExportDialog<Map<String, dynamic>>(
              context,
              title: '登录信息',
              localFileName: () => 'account',
              onExport: () =>
                  Utils.jsonEncoder.convert(Accounts.account.toMap()),
              onImport: Accounts.importJsonAccount,
            ),
          ),
          ListTile(
            key: const ValueKey('about:导入/导出设置'),
            title: const Text('导入/导出设置'),
            dense: false,
            onTap: () => showImportExportDialog<Map<String, dynamic>>(
              context,
              title: '设置',
              localFileName: () => 'setting_${DeviceUtils.platformName}',
              onExport: GStorage.exportAllSettings,
              onImport: GStorage.importAllJsonSettings,
            ),
          ),
          ListTile(
            key: const ValueKey('about:导入/导出所有数据'),
            title: const Text('导入/导出所有数据'),
            dense: false,
            onTap: () => showDataImportExportDialog(context),
          ),
          ListTile(
            key: const ValueKey('about:重置所有设置'),
            title: const Text('重置所有设置'),
            onTap: () => showDialog(
              context: context,
              builder: (context) {
                return SimpleDialog(
                  clipBehavior: Clip.hardEdge,
                  title: const Text('是否重置所有设置？'),
                  children: [
                    DialogOption(
                      onPressed: () async {
                        Get.back();
                        await Future.wait([
                          GStorage.setting.clear(),
                          GStorage.video.clear(),
                        ]);
                        MxConfigBus.instance.notifyAll();
                        SmartDialog.showToast('重置成功');
                      },
                      child: const Text('重置可导出的设置', style: style),
                    ),
                    DialogOption(
                      onPressed: () async {
                        Get.back();
                        await GStorage.clear();
                        SmartDialog.showToast('重置成功');
                      },
                      child: const Text('重置所有数据（含登录信息）', style: style),
                    ),
                  ],
                );
              },
            ),
          ),
        ]),
      ],
    );
    if (showAppBar) {
      return MxProgressiveScaffold(
        title: const Text('关于'),
        body: list,
      );
    }
    return SimpleScaffold(body: list);
  }
}
