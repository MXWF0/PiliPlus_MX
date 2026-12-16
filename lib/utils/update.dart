import 'dart:io' show HttpHeaders, Platform;

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/browser_ua.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:html/parser.dart' as html;
import 'package:material_ui/material_ui.dart';

abstract final class Update {
  static final _versionPattern = RegExp(
    r'^v?(\d+)\.(\d+)\.(\d+)(?:-mx)?(?:\+[\w.-]+)?$',
    caseSensitive: false,
  );
  static final _universalApk = RegExp(
    r'^piliplus_mx_\d+\.\d+\.\d+(?:-mx)?(?:[+_]\d+)?\.apk$',
  );

  static List<int>? _version(String name) => _versionPattern
      .firstMatch(name)
      ?.groups(const [1, 2, 3])
      .map((part) => int.parse(part!))
      .toList();

  static int _compareVersions(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      final difference = a[i].compareTo(b[i]);
      if (difference != 0) return difference;
    }
    return 0;
  }

  static Map<String, dynamic>? latestMxRelease(
    Object? releases, {
    required String currentVersion,
  }) {
    if (releases is! List) throw const FormatException('Invalid release list');
    final installed = _version(currentVersion);
    if (installed == null) return null;
    var latest = installed;
    Map<String, dynamic>? selected;
    for (final release in releases.whereType<Map<String, dynamic>>()) {
      if (release['draft'] != false ||
          release['prerelease'] != false ||
          release['tag_name'] is! String ||
          release['assets'] is! List) {
        continue;
      }
      final version = _version(release['tag_name'] as String);
      if (version == null || _compareVersions(version, latest) <= 0) {
        continue;
      }
      final assets = (release['assets'] as List)
          .whereType<Map<String, dynamic>>()
          .where((asset) {
            if (asset['name'] is! String ||
                asset['browser_download_url'] is! String) {
              return false;
            }
            final name = asset['name'] as String;
            if (!name.toLowerCase().startsWith('piliplus_mx_')) return false;
            final url = Uri.tryParse(asset['browser_download_url'] as String)
                ?.normalizePath();
            return url != null &&
                url.scheme == 'https' &&
                url.host == 'github.com' &&
                url.port == 443 &&
                url.userInfo.isEmpty &&
                url.pathSegments.length == 6 &&
                url.pathSegments[4].isNotEmpty &&
                url.pathSegments.last == name &&
                url.pathSegments.every(
                  (segment) =>
                      segment != '.' &&
                      segment != '..' &&
                      !segment.contains('/') &&
                      !segment.contains('\\'),
                ) &&
                url.path.toLowerCase().startsWith(
                  '/${Constants.mxRepository.toLowerCase()}/releases/download/',
                );
          })
          .toList();
      if (assets.isEmpty) continue;
      latest = version;
      selected = {...release, 'assets': assets};
    }
    return selected;
  }

  static Future<Map<String, dynamic>?> fetchMxRelease(
    Dio client, {
    String currentVersion = BuildConfig.versionName,
  }) async {
    const anonymous = {'account': NoAccount()};
    try {
      final res = await client.get<Object?>(
        Api.mxReleases,
        options: Options(
          headers: {
            'user-agent': BrowserUa.mob,
            'accept': 'application/vnd.github+json',
          },
          followRedirects: false,
          extra: anonymous,
        ),
      );
      return latestMxRelease(res.data, currentVersion: currentVersion);
    } on DioException catch (error) {
      if (error.type == DioExceptionType.cancel) rethrow;
      debugPrint('MX releases API unavailable: $error');
    } on FormatException catch (error) {
      debugPrint('Invalid MX releases API response: $error');
    }

    // The public website remains available when the API quota is exhausted.
    const releases = '${Constants.mxSourceCodeUrl}/releases';
    final latest = await client.get<String>(
      '$releases/latest',
      options: Options(
        responseType: ResponseType.plain,
        followRedirects: false,
        validateStatus: (status) => status == 302,
        extra: anonymous,
      ),
    );
    const prefix = '$releases/tag/';
    final location = latest.headers.value(HttpHeaders.locationHeader);
    if (location == null || !location.startsWith(prefix)) {
      throw const FormatException('Unexpected MX release location');
    }
    final tag = location.substring(prefix.length);
    final version = _version(tag);
    if (version == null) throw const FormatException('Invalid MX release tag');
    final installed = _version(currentVersion);
    if (installed != null && _compareVersions(version, installed) <= 0) {
      return null;
    }
    final assetsPage = await client.get<String>(
      '$releases/expanded_assets/$tag',
      options: Options(
        responseType: ResponseType.plain,
        followRedirects: false,
        extra: anonymous,
      ),
    );
    final assets = [
      for (final a
          in html.parseFragment(assetsPage.data).querySelectorAll('a[href]'))
        if (a.attributes['href'] case final path?
            when path.startsWith(
              '/${Constants.mxRepository}/releases/download/$tag/',
            ))
          <String, dynamic>{
            'name': Uri.parse(path).pathSegments.last,
            'browser_download_url': 'https://github.com$path',
          },
    ];
    final release = latestMxRelease([
      <String, dynamic>{
        'draft': false,
        'prerelease': false,
        'tag_name': tag,
        'assets': assets,
      },
    ], currentVersion: currentVersion);
    if (release == null) throw const FormatException('Missing MX release APK');
    return release;
  }

  // 检查 MX 分支更新
  static Future<void> checkUpdate([bool isAuto = true]) async {
    if (kDebugMode) return;
    if (!isAuto) SmartDialog.showToast('正在检查 MX 版更新…');
    try {
      final data = await fetchMxRelease(Request.http11Dio);
      if (data == null) {
        if (!isAuto) SmartDialog.showToast('暂无更新的 MX 版');
      } else {
        SmartDialog.show(
          animationType: SmartAnimationType.centerFade_otherSlide,
          builder: (context) {
            final colorScheme = ColorScheme.of(context);
            Widget downloadBtn(String text, {String? ext}) => TextButton(
              onPressed: () => onDownload(data, ext: ext),
              child: Text(text),
            );
            return AlertDialog(
              title: const Text('发现 MX 版更新'),
              content: SizedBox(
                height: 280,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${data['tag_name']}',
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(height: 8),
                      if (data['body'] case final String body) Text(body),
                      TextButton(
                        onPressed: () => PageUtils.launchURL(
                          '${Constants.mxSourceCodeUrl}/commits/main',
                        ),
                        child: Text(
                          "点此查看完整更新(即commit)内容",
                          style: TextStyle(color: colorScheme.primary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                if (isAuto)
                  TextButton(
                    onPressed: () {
                      SmartDialog.dismiss();
                      GStorage.putSetting(SettingBoxKey.autoUpdate, false);
                    },
                    child: Text(
                      '不再提醒',
                      style: TextStyle(color: colorScheme.outline),
                    ),
                  ),
                TextButton(
                  onPressed: SmartDialog.dismiss,
                  child: Text(
                    '取消',
                    style: TextStyle(color: colorScheme.outline),
                  ),
                ),
                if (Platform.isWindows) ...[
                  downloadBtn('zip', ext: 'zip'),
                  downloadBtn('exe', ext: 'exe'),
                ] else if (Platform.isLinux) ...[
                  downloadBtn('rpm', ext: 'rpm'),
                  downloadBtn('deb', ext: 'deb'),
                  downloadBtn('targz', ext: 'tar.gz'),
                ] else
                  downloadBtn('下载 MX 版'),
              ],
            );
          },
        );
      }
    } on DioException catch (error) {
      debugPrint('MX update check failed: $error');
      if (!isAuto) {
        SmartDialog.showToast(
          error.type == DioExceptionType.badResponse
              ? 'MX 更新源返回异常'
              : '无法连接 MX 更新源',
        );
      }
    } on FormatException catch (error) {
      debugPrint('MX update response is invalid: $error');
      if (!isAuto) SmartDialog.showToast('MX 更新源返回异常');
    }
  }

  static Map<String, dynamic>? matchingAsset(
    Iterable<Map<String, dynamic>> assets, {
    required String platform,
    Iterable<String> supportedAbis = const [],
    String? ext,
  }) {
    final system = platform.toLowerCase();
    if (system == 'android') {
      for (final abi in supportedAbis) {
        for (final asset in assets) {
          final name = (asset['name'] as String).toLowerCase();
          final suffix = '${abi.toLowerCase()}.apk';
          if (name.endsWith('_$suffix') || name.endsWith('-$suffix')) {
            return asset;
          }
        }
      }
      if (supportedAbis.contains('arm64-v8a')) {
        for (final asset in assets) {
          if (_universalApk.hasMatch((asset['name'] as String).toLowerCase())) {
            return asset;
          }
        }
      }
    } else {
      for (final asset in assets) {
        final name = (asset['name'] as String).toLowerCase();
        if (name.contains(system) &&
            (ext == null ||
                ext.isEmpty ||
                name.endsWith('.${ext.toLowerCase()}'))) {
          return asset;
        }
      }
    }
    return null;
  }

  // 下载适用于当前系统的安装包
  static Future<void> onDownload(Map data, {String? ext}) async {
    SmartDialog.dismiss();
    try {
      final asset = matchingAsset(
        (data['assets'] as List).cast<Map<String, dynamic>>(),
        platform: Platform.operatingSystem,
        supportedAbis: Platform.isAndroid
            ? (await DeviceInfoPlugin().androidInfo).supportedAbis
            : const [],
        ext: ext,
      );
      if (asset != null) {
        PageUtils.launchURL(asset['browser_download_url']);
        return;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('download error: $e');
    }
    PageUtils.launchURL('${Constants.mxSourceCodeUrl}/releases');
  }
}
