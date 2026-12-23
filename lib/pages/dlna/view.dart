import 'dart:async';
import 'dart:io' show Platform;

import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/loading_widget/loading_widget.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/dlna/dlna_remote_controller.dart';
import 'package:PiliPlus/mx/dlna/dlna_remote_panel.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/dlna_utils.dart';
import 'package:PiliPlus/utils/permission_handler.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:dlna_dart/dlna.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class DLNAPage extends StatefulWidget {
  const DLNAPage({super.key});

  @override
  State<DLNAPage> createState() => _DLNAPageState();
}

class _DLNAPageState extends State<DLNAPage> {
  final _searcher = DLNAManager();
  final Map<String, DLNADevice> _deviceList = {};
  late final DlnaCastRequest _request = switch (Get.arguments) {
    final DlnaCastRequest request => request,
    _ => DlnaCastRequest(
      media: (
        url: Get.parameters['url']!,
        title: Get.parameters['title'] ?? '投屏视频',
      ),
    ),
  };

  Timer? _timer;
  bool _isSearching = false;
  PermissionStatus? _permissionStatus;
  String? _searchError;
  DlnaRemoteController? _remote;
  String? _lastDeviceKey;

  @override
  void initState() {
    super.initState();
    _onSearch(isInit: true);
  }

  Future<void> _onSearch({bool isInit = false}) async {
    if (_isSearching) return;
    _isSearching = true;
    _permissionStatus = null;
    _searchError = null;
    if (!isInit && mounted) {
      _deviceList.clear();
      setState(() {});
    }
    try {
      // PiliPlus targets API 37; older systems do not require this permission.
      if (Platform.isAndroid && DeviceUtils.sdkInt >= 37) {
        final status = await Permission.accessLocalNetwork.request();
        if (!mounted) return;
        _permissionStatus = status;
        if (!status.isGranted) return;
      }
      final deviceManager = await _searcher.start();
      if (!mounted) return;
      _timer = Timer(const Duration(seconds: 20), _searcher.stop);
      await for (final deviceList in deviceManager.devices.stream) {
        if (mounted) {
          _deviceList.addAll(deviceList);
          setState(() {});
        }
      }
    } on Exception catch (error, stack) {
      Utils.reportError(error, stack);
      _searchError = '搜索设备失败，请检查网络后重试';
    } finally {
      _timer?.cancel();
      _timer = null;
      _searcher.stop();
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _connect(String key, DLNADevice device) async {
    final previous = _remote;
    if (previous?.busy == true || key == _lastDeviceKey) return;
    normalizeLegacyDlnaControlUrls(device);
    final remote = DlnaRemoteController(device, _request);
    setState(() {
      _remote = remote;
      _lastDeviceKey = key;
    });
    if (previous != null) {
      if (previous.playing) unawaited(previous.playPause());
      previous.dispose();
    }
    if (!mounted || _remote != remote) return;
    await remote.connect();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    _searcher.stop();
    _remote?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return MxProgressiveScaffold(
      title: const Text('投屏'),
      actions: [
        MxToolbarActions(
          children: [
            IconButton(
              tooltip: '搜索',
              onPressed: _onSearch,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ],
      body: CustomScrollView(
        slivers: [
          const MxToolbarSpacer(),
          if (_isSearching) linearLoading,
          if (_remote case final remote?)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(WeekoStyle.pageInset),
                child: DlnaRemotePanel(remote: remote),
              ),
            ),
          ViewSliverSafeArea(sliver: _buildBody(colorScheme)),
        ],
      ),
    );
  }

  Widget _buildBody(ColorScheme colorScheme) {
    if (!_isSearching && _deviceList.isEmpty) {
      if (_permissionStatus case final status? when !status.isGranted) {
        final permanentlyDenied = status.isPermanentlyDenied;
        return HttpError(
          errMsg: permanentlyDenied
              ? '局域网权限未授权，请在系统设置中允许附近的设备，返回后点击搜索'
              : '需要局域网权限才能搜索投屏设备',
          btnText: permanentlyDenied ? '前往设置' : '授予权限',
          onReload: permanentlyDenied ? openAppSettings : _onSearch,
        );
      }
      return HttpError(
        errMsg: _searchError ?? '没有设备',
        onReload: _onSearch,
      );
    }
    if (_deviceList.isNotEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(WeekoStyle.pageInset),
          child: WeekoSection(
            title: '局域网设备',
            child: Column(
              children: [
                for (final entry in _deviceList.entries)
                  ListTile(
                    title: Text(entry.value.info.friendlyName),
                    subtitle: Text(entry.key),
                    selectedColor: colorScheme.primary,
                    selected: entry.key == _lastDeviceKey,
                    onTap: () => _connect(entry.key, entry.value),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return const SliverToBoxAdapter();
  }
}
