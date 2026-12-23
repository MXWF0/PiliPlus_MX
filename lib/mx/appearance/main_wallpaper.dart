import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/motion/cover_motion.dart';
import 'package:PiliPlus/common/widgets/scroll_under_toolbar.dart';
import 'package:PiliPlus/mx/appearance/wallpaper_pages.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:synchronized/synchronized.dart';
import 'package:uuid/uuid.dart';

class MainWallpaper {
  MainWallpaper(Directory supportDirectory, {Brightness? mode})
    : _file = File(
        path.join(
          supportDirectory.path,
          mode == null
              ? 'main_wallpaper.png'
              : 'main_wallpaper_${mode.name}.png',
        ),
      ) {
    selected = ValueNotifier(_file.existsSync() ? _file : null);
  }

  static final instance = MainWallpaper(Directory(appSupportDirPath));
  // Old installations share one image. Only a replacement writes a
  // per-brightness file, leaving the other appearance and original intact.
  static final _images = {
    for (final mode in Brightness.values)
      mode: MainWallpaper(Directory(appSupportDirPath), mode: mode),
  };
  static MainWallpaper imageFor(Brightness mode) => _images[mode]!;
  static File? fileFor(Brightness mode) =>
      imageFor(mode).selected.value ?? instance.selected.value;

  static bool shared(Map<String, double> values) => values['shared'] == 1;

  static Brightness styleMode(Map<String, double> values, Brightness mode) =>
      shared(values)
      ? Brightness.values[values['sharedMode']?.toInt() ??
            Brightness.light.index]
      : mode;

  static double parameter(
    Map<String, double> values,
    Brightness mode,
    String key,
  ) => values['${mode.name}.$key'] ?? values[key]!;

  static String pageKey(String? path) => switch (path) {
    null || '' => '/other',
    '/dynamicDetail-Copy' => '/dynamicDetail',
    '/LogPage' => '/logs',
    final String name when name.startsWith('/mall/') => '/mall',
    _ => wallpaperPages.containsKey(path) ? path : '/other',
  };

  static const primary = {'/home', '/dynamics', '/mine'};
  static bool applies(Map<String, double> values, String page) =>
      (values['page:$page'] ?? (primary.contains(page) ? 1 : 0)) == 1;

  static BackgroundKind kind(Map<String, double> values, Brightness mode) {
    final saved = values['${mode.name}.kind'];
    if (saved != null) return BackgroundKind.values[saved.toInt()];
    return fileFor(mode) == null ? BackgroundKind.system : BackgroundKind.image;
  }

  static Color color(Map<String, double> values, Brightness mode) => Color(
    values['${mode.name}.color']?.toInt() ??
        (mode == Brightness.light ? 0xffeef3f6 : 0xff192126),
  );

  static final style = ValueNotifier<Map<String, double>>({
    'shared': GStorage.setting.get(SettingBoxKey.wallpaperStyle) == null
        ? 1
        : 0,
    'light': 20,
    'dark': 20,
    'blur': 0,
    'x': 0,
    'y': 0,
    'zoom': 100,
    for (final entry in (GStorage.setting.get(
      SettingBoxKey.wallpaperStyle,
      defaultValue: const {},
    ) as Map).entries)
      if (entry.key is String && entry.value is num)
        entry.key as String: (entry.value as num).toDouble(),
  });

  static Future<void> saveStyle() =>
      GStorage.putSetting(SettingBoxKey.wallpaperStyle, style.value);

  static const maxInputBytes = 24 * 1024 * 1024;
  static const _maxEdge = 1920;

  final File _file;
  final _writes = Lock();
  late final ValueNotifier<File?> selected;

  Future<void> replace(Uint8List bytes) => _writes.synchronized(() async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final ByteData encoded;
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final width = descriptor.width;
        final height = descriptor.height;
        final codec = await descriptor.instantiateCodec(
          targetWidth: width >= height && width > _maxEdge ? _maxEdge : null,
          targetHeight: height > width && height > _maxEdge ? _maxEdge : null,
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            encoded =
                await frame.image.toByteData(format: .png) ??
                (throw const FormatException('无法编码图片'));
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } on Exception catch (error) {
      throw FormatException('无法处理这张图片', error);
    } finally {
      buffer.dispose();
    }

    await _file.parent.create(recursive: true);
    await _removePendingFiles();
    final pending = File('${_file.path}.${const Uuid().v4()}.tmp');
    try {
      await pending.writeAsBytes(
        encoded.buffer.asUint8List(
          encoded.offsetInBytes,
          encoded.lengthInBytes,
        ),
        flush: true,
      );
      await pending.rename(_file.path);
    } finally {
      try {
        await pending.delete();
      } on PathNotFoundException {
        // The file has already been renamed into place.
      } on FileSystemException catch (error) {
        debugPrint('Wallpaper temporary file cleanup: ${error.message}');
      }
    }
    await FileImage(_file).evict();
    selected.value = File(_file.path);
  });

  Future<void> remove() => _writes.synchronized(() async {
    await _removePendingFiles();
    try {
      await _file.delete();
    } on PathNotFoundException {
      // Removing the wallpaper is idempotent.
    }
    await FileImage(_file).evict();
    selected.value = null;
  });

  Future<void> _removePendingFiles() async {
    try {
      if (!_file.parent.existsSync()) return;
      final prefix = '${path.basename(_file.path)}.';
      await for (final entry in _file.parent.list(followLinks: false)) {
        final name = path.basename(entry.path);
        if (entry is File && name.startsWith(prefix) && name.endsWith('.tmp')) {
          try {
            await entry.delete();
          } on PathNotFoundException {
            // Ignored: temporary file already removed.
          } on FileSystemException catch (error) {
            debugPrint('Wallpaper temporary file cleanup: ${error.message}');
          }
        }
      }
    } on PathNotFoundException {
      // Ignored: parent directory disappeared.
    } on FileSystemException catch (error) {
      debugPrint('Wallpaper temporary directory listing: ${error.message}');
    }
  }
}

class MainWallpaperImage extends StatelessWidget {
  const MainWallpaperImage({
    super.key,
    required this.file,
    this.cacheWidth,
    this.cacheHeight,
  });

  final File file;
  final int? cacheWidth;
  final int? cacheHeight;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final wash = AdvancedMaterials.isEnabled(context)
        ? AdvancedMaterials.tint(colors)
        : colors.surface;
    final ImageProvider<Object> provider =
        cacheWidth == null && cacheHeight == null
        ? FileImage(file)
        : ResizeImage(
            _WallpaperPreviewImage(file),
            width: cacheWidth,
            height: cacheHeight,
            policy: ResizeImagePolicy.fit,
          );
    return ValueListenableBuilder(
      valueListenable: MainWallpaper.style,
      builder: (context, values, _) {
        final mode = MainWallpaper.styleMode(values, colors.brightness);
        final intensity = values[mode.name]!.clamp(0, 100);
        final blur = MainWallpaper.parameter(
          values,
          mode,
          'blur',
        ).clamp(0.0, 24.0);
        final zoom =
            MainWallpaper.parameter(
              values,
              mode,
              'zoom',
            ).clamp(100, 200) /
            100;
        final anchor = Alignment(
          MainWallpaper.parameter(
                values,
                mode,
                'x',
              ).clamp(-100, 100) /
              100,
          MainWallpaper.parameter(
                values,
                mode,
                'y',
              ).clamp(-100, 100) /
              100,
        );
        Widget image = Image(
          alignment: anchor,
          image: provider,
          key: ObjectKey(file),
          fit: .cover,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          color: wash.withValues(alpha: 1 - intensity / 100),
          colorBlendMode: .srcATop,
          errorBuilder: (_, _, _) => ColoredBox(color: colors.surface),
        );
        if (zoom != 1) {
          image = ClipRect(
            child: Transform.scale(
              scale: zoom,
              alignment: anchor,
              child: image,
            ),
          );
        }
        if (blur > 0) {
          image = RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: blur,
                sigmaY: blur,
                tileMode: ui.TileMode.clamp,
              ),
              child: image,
            ),
          );
        }
        return FadeTransition(
          opacity:
              CoverUnderlayProgress.maybeOf(context) ??
              kAlwaysCompleteAnimation,
          child: image,
        );
      },
    );
  }
}

// Each replacement publishes a new File instance at the same path.
class _WallpaperPreviewImage extends FileImage {
  const _WallpaperPreviewImage(super.file);

  @override
  bool operator ==(Object other) =>
      other is _WallpaperPreviewImage && identical(file, other.file);

  @override
  int get hashCode => identityHashCode(file);
}

enum BackgroundKind { system, color, image }

class PageBackground extends StatelessWidget {
  const PageBackground({
    super.key,
    required this.page,
    required this.child,
    this.primary = false,
  });

  final String page;
  final Widget child;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mode = theme.brightness;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return ValueListenableBuilder(
      valueListenable: MainWallpaper.style,
      child: child,
      builder: (context, values, content) {
        final styleMode = MainWallpaper.styleMode(values, mode);
        final kind = MainWallpaper.applies(values, page)
            ? MainWallpaper.kind(values, styleMode)
            : BackgroundKind.system;
        final file = kind == BackgroundKind.image
            ? MainWallpaper.fileFor(styleMode)
            : null;
        final color = kind == BackgroundKind.color
            ? MainWallpaper.color(values, styleMode)
            : null;
        final active = color != null || file != null;
        // Keep the page subtree at the same position across updates. Only
        // crossfade the backing, never put glass or video in the opacity pass.
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: !active
                      ? null
                      : RepaintBoundary(
                          key: ValueKey((file, color, mode)),
                          child: ColoredBox(
                            color: color ?? theme.scaffoldBackgroundColor,
                            child: file == null
                                ? const SizedBox.expand()
                                : SizedBox.expand(
                                    child: MainWallpaperImage(file: file),
                                  ),
                          ),
                        ),
                ),
              ),
            ),
            ToolbarWallpaper(
              visible: active,
              child: primary
                  ? content!
                  : Theme(
                      data: active
                          ? theme.copyWith(
                              canvasColor: Colors.transparent,
                              scaffoldBackgroundColor: Colors.transparent,
                            )
                          : theme,
                      child: content!,
                    ),
            ),
          ],
        );
      },
    );
  }
}
