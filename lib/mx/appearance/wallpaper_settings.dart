import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:PiliPlus/mx/appearance/main_wallpaper.dart';
import 'package:PiliPlus/mx/appearance/wallpaper_pages.dart';
import 'package:PiliPlus/pages/setting/slide_color_picker.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class WallpaperSettings extends StatefulWidget {
  const WallpaperSettings({super.key});

  @override
  State<WallpaperSettings> createState() => _WallpaperSettingsState();
}

class _WallpaperSettingsState extends State<WallpaperSettings> {
  Brightness? _editing;
  Brightness get mode => MainWallpaper.styleMode(
    MainWallpaper.style.value,
    _editing ?? Theme.of(context).brightness,
  );
  String get prefix => mode.name;

  Future<void> _save(Map<String, double> changes) {
    MainWallpaper.style.value = {...MainWallpaper.style.value, ...changes};
    return MainWallpaper.saveStyle();
  }

  Future<void> _setKind(BackgroundKind kind) =>
      _save({'$prefix.kind': kind.index.toDouble()});

  Future<void> _choosePages(Set<String> selected) async {
    final pages = await showDialog<Set<String>>(
      context: context,
      builder: (_) => WallpaperPages(selected: selected),
    );
    if (pages != null) {
      await _save({
        for (final page in wallpaperPages.keys)
          'page:$page': pages.contains(page) ? 1 : 0,
      });
    }
  }

  void _chooseColor(Color color) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        clipBehavior: Clip.hardEdge,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        title: Text(mode == Brightness.dark ? '深色模式背景' : '浅色模式背景'),
        content: SlideColorPicker(
          color: color,
          onChanged: (value) {
            if (value != null) {
              _save({
                '$prefix.color': value.toARGB32().toDouble(),
                '$prefix.kind': BackgroundKind.color.index.toDouble(),
              });
            }
          },
        ),
      ),
    );
  }

  bool _busy = false;
  String? _error;

  Future<void> _chooseImage() async {
    final target = MainWallpaper.imageFor(mode);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await FilePicker.pickFile(type: .image);
      if (file == null || !mounted) return;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (bytes.length + chunk.length > MainWallpaper.maxInputBytes) {
          throw const FormatException('请选择不超过 24 MB 的图片');
        }
        bytes.add(chunk);
      }
      await target.replace(bytes.takeBytes());
      if (mounted) await _setKind(BackgroundKind.image);
    } on FormatException catch (error) {
      _error = error.message;
    } on FileSystemException catch (error) {
      _error = '无法保存背景：${error.osError?.message ?? error.message}';
    } on PlatformException catch (error) {
      _error = '无法选择图片：${error.message ?? error.code}';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final previewWidth =
        (math.min(420.0, math.max(1.0, MediaQuery.sizeOf(context).width - 80)) *
                MediaQuery.devicePixelRatioOf(context))
            .ceil();
    final theme = mode == Brightness.dark
        ? ThemeUtils.darkTheme
        : ThemeUtils.lightTheme;
    return PopScope(
      canPop: !_busy,
      child: ValueListenableBuilder(
        valueListenable: MainWallpaper.style,
        builder: (context, values, _) {
          final file = MainWallpaper.fileFor(mode);
          final kind = MainWallpaper.kind(values, mode);
          final color = MainWallpaper.color(values, mode);
          final selected = wallpaperPages.keys
              .where((page) => MainWallpaper.applies(values, page))
              .toSet();
          return AlertDialog(
            scrollable: true,
            title: const Text('自定义背景'),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                spacing: 10,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('亮暗色保持相同'),
                    value: MainWallpaper.shared(values),
                    onChanged: _busy
                        ? null
                        : (v) => _save({
                            'shared': v ? 1 : 0,
                            if (v) 'sharedMode': mode.index.toDouble(),
                          }),
                  ),
                  if (!MainWallpaper.shared(values))
                    SegmentedButton<Brightness>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: Brightness.light,
                          icon: Icon(Icons.light_mode_outlined),
                          label: Text('浅色'),
                        ),
                        ButtonSegment(
                          value: Brightness.dark,
                          icon: Icon(Icons.dark_mode_outlined),
                          label: Text('深色'),
                        ),
                      ],
                      selected: {mode},
                      onSelectionChanged: _busy
                          ? null
                          : (v) => setState(() {
                              _editing = v.first;
                              _error = null;
                            }),
                    ),
                  ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(15)),
                    child: AspectRatio(
                      aspectRatio: 2.5,
                      child: Theme(
                        data: theme,
                        child: ColoredBox(
                          color: kind == BackgroundKind.color
                              ? color
                              : theme.scaffoldBackgroundColor,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (kind == BackgroundKind.image && file != null)
                                MainWallpaperImage(
                                  file: file,
                                  cacheWidth: previewWidth,
                                  cacheHeight: (previewWidth / 2.5).ceil(),
                                ),
                              Center(
                                child: Text(
                                  mode == Brightness.light
                                      ? '浅色模式预览'
                                      : '深色模式预览',
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SegmentedButton<BackgroundKind>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: BackgroundKind.system,
                        label: Text('默认'),
                      ),
                      ButtonSegment(
                        value: BackgroundKind.color,
                        label: Text('纯色'),
                      ),
                      ButtonSegment(
                        value: BackgroundKind.image,
                        label: Text('图片'),
                      ),
                    ],
                    selected: {kind},
                    onSelectionChanged: _busy
                        ? null
                        : (v) {
                            if (v.first == BackgroundKind.image &&
                                file == null) {
                              _chooseImage();
                            } else {
                              _setKind(v.first);
                            }
                          },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.layers_outlined),
                    title: const Text('生效页面'),
                    subtitle: Text(
                      kind == BackgroundKind.system
                          ? '默认'
                          : '已选 ${selected.length} 个页面',
                    ),
                    trailing: kind == BackgroundKind.system
                        ? null
                        : const Icon(Icons.chevron_right),
                    enabled: kind != BackgroundKind.system && !_busy,
                    onTap: kind == BackgroundKind.system || _busy
                        ? null
                        : () => _choosePages(selected),
                  ),
                  if (kind == BackgroundKind.color)
                    OutlinedButton.icon(
                      onPressed: () => _chooseColor(color),
                      icon: const Icon(Icons.palette_outlined),
                      label: Text(
                        '调整颜色  #${(color.toARGB32() & 0xffffff).toRadixString(16).toUpperCase().padLeft(6, '0')}',
                      ),
                    ),
                  if (kind == BackgroundKind.image) ...[
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _chooseImage,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(file == null ? '选择图片' : '更换图片'),
                    ),
                    if (file != null) ...[
                      for (final (key, label, min, max) in [
                        (prefix, '可见度', 0, 100),
                        ('blur', '模糊', 0, 24),
                        ('zoom', '缩放', 100, 200),
                        ('x', '水平焦点', -100, 100),
                        ('y', '垂直焦点', -100, 100),
                      ])
                        Builder(
                          builder: (context) {
                            final value = MainWallpaper.parameter(
                              values,
                              mode,
                              key,
                            ).clamp(min.toDouble(), max.toDouble());
                            return Row(
                              children: [
                                Text(label),
                                Expanded(
                                  child: Slider(
                                    value: value,
                                    min: min.toDouble(),
                                    max: max.toDouble(),
                                    onChanged: _busy
                                        ? null
                                        : (v) => MainWallpaper.style.value = {
                                            ...MainWallpaper.style.value,
                                            key == prefix
                                                ? prefix
                                                : '$prefix.$key': v
                                                .roundToDouble(),
                                          },
                                    onChangeEnd: (_) =>
                                        MainWallpaper.saveStyle(),
                                  ),
                                ),
                                SizedBox(
                                  width: 46,
                                  child: Text(
                                    "${value.round()}${key == 'blur' ? '' : '%'}",
                                    textAlign: TextAlign.end,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _save({
                                prefix: 20,
                                '$prefix.x': 0,
                                '$prefix.y': 0,
                                '$prefix.zoom': 100,
                                '$prefix.blur': 0,
                              }),
                        child: const Text('重置显示参数'),
                      ),
                    ],
                  ],
                  if (_busy) const LinearProgressIndicator(),
                  if (_error case final message?)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        message,
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              if (kind != BackgroundKind.system)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _setKind(BackgroundKind.system),
                  child: const Text('恢复默认'),
                ),
              FilledButton(
                onPressed: _busy ? null : () => Navigator.pop(context),
                child: const Text('完成'),
              ),
            ],
          );
        },
      ),
    );
  }
}
