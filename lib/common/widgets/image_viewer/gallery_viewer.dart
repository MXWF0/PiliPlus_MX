/*
 * This file is part of PiliPlus
 *
 * PiliPlus is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * PiliPlus is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with PiliPlus.  If not, see <https://www.gnu.org/licenses/>.
 */

import 'dart:async';
import 'dart:io' show File, Platform;
import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/colored_box_transition.dart';
import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/gesture/image_double_tap_gesture_recognizer.dart';
import 'package:PiliPlus/common/widgets/gesture/image_horizontal_drag_gesture_recognizer.dart';
import 'package:PiliPlus/common/widgets/gesture/image_tap_gesture_recognizer.dart';
import 'package:PiliPlus/common/widgets/image_viewer/image.dart';
import 'package:PiliPlus/common/widgets/image_viewer/loading_indicator.dart';
import 'package:PiliPlus/common/widgets/image_viewer/viewer.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show tabBarScrollPhysics;
import 'package:PiliPlus/main.dart' show tmpPadding;
import 'package:PiliPlus/models/common/image_preview_type.dart';
import 'package:PiliPlus/plugin/pl_player/utils/fullscreen.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/extension/string_ext.dart';
import 'package:PiliPlus/utils/image_utils.dart';
import 'package:PiliPlus/utils/max_screen_size.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/gestures.dart' show LongPressGestureRecognizer;
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart' as fw show Image;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart' hide Image;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

///
/// created by dom on 2026/02/14
///

class GalleryViewer extends StatefulWidget {
  const GalleryViewer({
    super.key,
    this.minScale = 1.0,
    this.maxScale = 8.0,
    required this.quality,
    required this.sources,
    this.initIndex = 0,
    this.onPageChanged,
    this.tag = '',
    this.indexedHeroTags = false,
  });

  final double minScale;
  final double maxScale;
  final int quality;
  final List<SourceModel> sources;
  final int initIndex;
  final ValueChanged<int>? onPageChanged;
  final String tag;
  final bool indexedHeroTags;

  @override
  State<GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<GalleryViewer>
    with SingleTickerProviderStateMixin {
  late Size _containerSize;
  late final int _quality;
  late final RxInt _currIndex;
  final _decoded = <int>{};
  EdgeInsets? _padding;

  late bool _hasInit = false;
  Player? _player;
  VideoController? _videoController;

  late final PageController _pageController;

  late final ImageTapGestureRecognizer _tapGestureRecognizer;
  late final ImageDoubleTapGestureRecognizer _doubleTapGestureRecognizer;
  late final ImageHorizontalDragGestureRecognizer
  _horizontalDragGestureRecognizer;
  ImageHorizontalDragGestureRecognizer horizontalDragGestureRecognizer() {
    return _horizontalDragGestureRecognizer;
  }

  late final LongPressGestureRecognizer _longPressGestureRecognizer;

  late final AnimationController _animateController;
  late final Animation<Color?> _opacityAnimation;
  double dx = 0, dy = 0;

  Offset _offset = Offset.zero;
  bool _dragging = false;

  String _getActualUrl(String url) {
    return _quality != 100
        ? ImageUtils.thumbnailUrl(url, _quality)
        : url.http2https;
  }

  Future<void> _initPlayer() async {
    assert(_player == null);
    final player = await Player.create();
    _videoController = await VideoController.create(player);
    if (!mounted) {
      player.dispose();
      _videoController = null;
      return;
    }
    _player = player;
    final currItem = widget.sources[_currIndex.value];
    if (currItem.sourceType == .livePhoto) {
      player.open(Media(currItem.liveUrl!));
      _currIndex.refresh();
    }
  }

  @override
  void initState() {
    super.initState();
    _quality = Pref.previewQ;
    _currIndex = widget.initIndex.obs;
    final item = widget.sources[widget.initIndex];
    _playIfNeeded(item);

    _pageController = PageController(initialPage: widget.initIndex);

    final gestureSettings = MediaQuery.maybeGestureSettingsOf(Get.context!);
    _tapGestureRecognizer = ImageTapGestureRecognizer()
      // ..onTap = _onTap
      ..gestureSettings = gestureSettings;
    if (PlatformUtils.isDesktop) {
      _tapGestureRecognizer.onSecondaryTapUp = _showDesktopMenu;
    }
    _doubleTapGestureRecognizer = ImageDoubleTapGestureRecognizer()
      ..onDoubleTap = () {}
      ..gestureSettings = gestureSettings;
    _horizontalDragGestureRecognizer = ImageHorizontalDragGestureRecognizer();
    _longPressGestureRecognizer = LongPressGestureRecognizer()
      ..onLongPress = _onLongPress
      ..gestureSettings = gestureSettings;

    Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        _tapGestureRecognizer.onTap = _onTap;
      }
    });

    _animateController = AnimationController(vsync: this);

    _opacityAnimation = _animateController.drive(
      ColorTween(
        begin: Colors.black,
        end: Colors.transparent,
      ),
    );
  }

  late final bool _hideSystemBar;

  void _initHideSystemBar() {
    if (Platform.isAndroid) {
      if (showSystemBar_) {
        final size = DeviceUtils.size;
        _hideSystemBar = !MaxScreenSize.isWindowMode(
          width: size.width,
          height: size.height,
        );
      } else {
        _hideSystemBar = false;
      }
    } else if (Platform.isIOS) {
      _hideSystemBar = showSystemBar_;
    } else {
      _hideSystemBar = false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_padding == null) {
      final padding = MediaQuery.viewPaddingOf(context);
      _padding = padding;
      _initHideSystemBar();
      if (_hideSystemBar) {
        tmpPadding = padding;
        hideSystemBar()!.whenComplete(
          () => WidgetsBinding.instance.addPostFrameCallback(
            (_) => tmpPadding = null,
          ),
        );
      }
    }
  }

  Matrix4 _onTransform(double val) {
    final scale = val.lerp(1.0, 0.25);

    final tmp = (1.0 - scale) / 2.0;
    return Matrix4.diagonal3Values(scale, scale, scale)..setTranslationRaw(
      _containerSize.width * tmp + _containerSize.height * val * dx,
      _containerSize.height * (val * dy + tmp),
      0,
    );
  }

  void _updateMoveAnimation() {
    dy = _offset.dy.sign;
    if (dy == 0) {
      dx = 0;
    } else {
      dx = _offset.dx / _offset.dy.abs();
    }
  }

  void _onDragStart(ScaleStartDetails details) {
    _dragging = true;

    if (_animateController.isAnimating) {
      _animateController.stop();
      // A second drag owns the current screen position, not the distance
      // where the previous finger released before the spring started.
      _offset =
          Offset(dx, dy) * (_animateController.value * _containerSize.height);
    } else {
      _offset = Offset.zero;
      _animateController.value = 0.0;
    }
    _updateMoveAnimation();
  }

  void _onDragUpdate(ScaleUpdateDetails details) {
    if (!_dragging || _animateController.isAnimating) {
      return;
    }

    _offset += details.focalPointDelta;
    _updateMoveAnimation();

    if (!_animateController.isAnimating) {
      _animateController.value = _offset.dy.abs() / _containerSize.height;
    }
  }

  void _onDragEnd(ScaleEndDetails details) {
    if (!_dragging || _animateController.isAnimating) {
      return;
    }

    _dragging = false;

    final progress = _animateController.value;
    if (progress == 0) return;
    final velocity =
        (details.velocity.pixelsPerSecond.dy * dy / _containerSize.height)
            .clamp(-3.0, 3.0);
    // Require a deliberate vertical move before accepting a short flick.
    if (progress > .2 || (progress > .06 && progress + velocity * .10 > .2)) {
      Get.back();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _animateController.value = 0;
    } else {
      _animateController.animateBackWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 625, damping: 50),
          progress,
          0,
          velocity.clamp(-25 * progress, 1.0),
          snapToEnd: true,
        ),
      );
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    _player = null;
    _videoController = null;
    _pageController.dispose();
    _animateController.dispose();
    _tapGestureRecognizer.dispose();
    _doubleTapGestureRecognizer
      ..onDoubleTapDown = null
      ..onDoubleTap = null
      ..dispose();
    _longPressGestureRecognizer.dispose();
    if (widget.quality != _quality) {
      for (final item in widget.sources) {
        if (item.sourceType == SourceType.networkImage) {
          CachedNetworkImageProvider(_getActualUrl(item.url)).evict();
        }
      }
    }
    Timer(const Duration(milliseconds: 200), _currIndex.close);
    super.dispose();
    if (_hideSystemBar) {
      showSystemBar();
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    _tapGestureRecognizer.addPointer(event);
    _doubleTapGestureRecognizer.addPointer(event);
    _longPressGestureRecognizer.addPointer(event);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: .opaque,
      onPointerDown: _onPointerDown,
      child: Stack(
        fit: .expand,
        alignment: .center,
        clipBehavior: .none,
        children: [
          ColoredBoxTransition(color: _opacityAnimation),
          LayoutBuilder(
            builder: (context, constraints) {
              _containerSize = constraints.biggest;
              return MatrixTransition(
                alignment: .topLeft,
                animation: _animateController,
                onTransform: _onTransform,
                child: PageView.builder(
                  controller: _pageController,
                  onPageChanged: _onPageChanged,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: tabBarScrollPhysics,
                  ),
                  itemCount: widget.sources.length,
                  itemBuilder: _itemBuilder,
                  horizontalDragGestureRecognizer:
                      horizontalDragGestureRecognizer,
                ),
              );
            },
          ),
          _buildIndicator,
        ],
      ),
    );
  }

  Widget get _buildIndicator => Positioned(
    bottom: _padding!.bottom + 8,
    left: 0,
    right: 0,
    child: IgnorePointer(
      child: Padding(
        padding: EdgeInsets.only(left: _padding!.left, right: _padding!.right),
        child: AnimatedBuilder(
          animation:
              ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation,
          builder: (context, child) =>
              ModalRoute.of(context)?.animation?.isCompleted == false
              ? const SizedBox.shrink()
              : child!,
          child: Center(
            child: SurfaceMaterial(
              kind: SurfaceMaterialKind.floatingActionButton,
              material: Material(
                color: ColorScheme.of(context).surface,
                shape: const StadiumBorder(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: Obx(
                    () => Text(
                      "${_currIndex.value + 1}/${widget.sources.length}",
                      style: TextStyle(
                        color: ColorScheme.of(context).onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  void _playIfNeeded(SourceModel item) {
    if (item.sourceType == .livePhoto) {
      if (_player != null) {
        _player!.open(Media(item.liveUrl!));
      } else if (!_hasInit) {
        _hasInit = true;
        _initPlayer();
      }
    }
  }

  void _onPageChanged(int index) {
    _player?.pause();
    _playIfNeeded(widget.sources[index]);
    _currIndex.value = index;
    widget.onPageChanged?.call(index);
  }

  late final ValueChanged<int>? _onChangePage = widget.sources.length == 1
      ? null
      : (int offset) {
          final currPage = _pageController.page?.round() ?? 0;
          final nextPage = (currPage + offset).clamp(
            0,
            widget.sources.length - 1,
          );
          if (nextPage != currPage) {
            _pageController.animateToPage(
              nextPage,
              duration: const Duration(milliseconds: 200),
              curve: Curves.ease,
            );
          }
        };

  // Match the viewer's initial scale, including its width cap on long images.
  Size _previewSize(Size image, bool long) =>
      long && image.height > _containerSize.height
      ? image * (math.min(_containerSize.width, 650.0) / image.width)
      : applyBoxFit(BoxFit.scaleDown, image, _containerSize).destination;

  Widget _heroFlightShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
    int index,
  ) {
    final item = widget.sources[index];
    final preview = item.previewImageProvider;
    final width = item.width;
    final height = item.height;
    if (preview != null && width != null && height != null) {
      final returning = flightDirection == HeroFlightDirection.pop;
      final thumb = returning ? toHeroContext : fromHeroContext;
      final thumbSize = (thumb.findRenderObject() as RenderBox).size;
      final imageSize = Size(width.toDouble(), height.toDouble());
      // Interpolate two fixed image sizes. Re-fitting to the moving Hero
      // frame causes a size jump when it crosses the image aspect ratio.
      final cover =
          imageSize *
          math.max(thumbSize.width / width, thumbSize.height / height);
      final expanded = _previewSize(imageSize, item.isLongPic);
      final endSize =
          expanded * (returning ? 1 - .75 * _animateController.value : 1.0);
      final provider = returning && _decoded.contains(index)
          ? CachedNetworkImageProvider(_getActualUrl(item.url))
          : preview;
      return AnimatedBuilder(
        animation: animation,
        child: fw.Image(
          image: provider,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
        ),
        builder: (context, child) {
          final size = Size.lerp(cover, endSize, animation.value)!;
          return ClipRRect(
            borderRadius: BorderRadius.lerp(
              item.heroBorderRadius ?? BorderRadius.zero,
              BorderRadius.zero,
              animation.value,
            )!,
            child: OverflowBox(
              alignment: item.isLongPic
                  ? Alignment.topCenter
                  : Alignment.center,
              minWidth: size.width,
              maxWidth: size.width,
              minHeight: size.height,
              maxHeight: size.height,
              child: child,
            ),
          );
        },
      );
    }

    final context = flightDirection == HeroFlightDirection.push
        ? fromHeroContext
        : toHeroContext;
    final size = (context.findRenderObject() as RenderBox).size;
    return AnimatedBuilder(
      animation: animation,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: (context.widget as Hero).child,
        ),
      ),
      builder: (context, child) => ClipRRect(
        borderRadius: BorderRadius.lerp(
          item.heroBorderRadius ?? BorderRadius.zero,
          BorderRadius.zero,
          animation.value,
        )!,
        child: child,
      ),
    );
  }

  Widget _legacyHeroFlightShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final context = flightDirection == HeroFlightDirection.push
        ? fromHeroContext
        : toHeroContext;
    final size = (context.findRenderObject() as RenderBox).size;
    return FittedBox(
      fit: BoxFit.fill,
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: (context.widget as Hero).child,
      ),
    );
  }

  Widget _itemBuilder(BuildContext context, int index) {
    final item = widget.sources[index];
    final Widget child;
    switch (item.sourceType) {
      case SourceType.fileImage:
        child = Image.file(
          File(item.url),
          filterQuality: .low,
          minScale: widget.minScale,
          maxScale: widget.maxScale,
          containerSize: _containerSize,
          onDragStart: _onDragStart,
          onDragUpdate: _onDragUpdate,
          onDragEnd: _onDragEnd,
          doubleTapGestureRecognizer: _doubleTapGestureRecognizer,
          horizontalDragGestureRecognizer: _horizontalDragGestureRecognizer,
          onChangePage: _onChangePage,
        );
      case SourceType.networkImage:
        final isLongPic = item.isLongPic;
        child = Image(
          image: CachedNetworkImageProvider(_getActualUrl(item.url)),
          minScale: widget.minScale,
          maxScale: widget.maxScale,
          containerSize: _containerSize,
          doubleTapGestureRecognizer: _doubleTapGestureRecognizer,
          horizontalDragGestureRecognizer: _horizontalDragGestureRecognizer,
          onChangePage: _onChangePage,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded || frame != null) {
              _decoded.add(index);
              return child;
            }
            if (widget.quality == _quality &&
                item.previewImageProvider == null) {
              return child;
            }
            final previewProvider =
                item.previewImageProvider ??
                ResizeImage.resizeIfNeeded(
                  _containerSize.width.cacheSize(context),
                  null,
                  CachedNetworkImageProvider(
                    ImageUtils.thumbnailUrl(item.url, widget.quality),
                  ),
                );
            // The decoded viewer and the preview may have different bounds.
            // Paint only one of them, including during the first-frame handoff.
            final preview = fw.Image(
              image: previewProvider,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
            );
            if (!widget.indexedHeroTags ||
                (item.width ?? 0) <= 1 ||
                (item.height ?? 0) <= 1) {
              return preview;
            }
            final size = Size(item.width!.toDouble(), item.height!.toDouble());
            final long = isLongPic && size.height > _containerSize.height;
            final bounds = _previewSize(size, isLongPic);
            return ClipRect(
              child: OverflowBox(
                alignment: long ? Alignment.topCenter : Alignment.center,
                minWidth: bounds.width,
                maxWidth: bounds.width,
                minHeight: bounds.height,
                maxHeight: bounds.height,
                child: preview,
              ),
            );
          },
          loadingBuilder: loadingBuilder,
          onDragStart: _onDragStart,
          onDragUpdate: _onDragUpdate,
          onDragEnd: _onDragEnd,
        );
        if (isLongPic && !widget.indexedHeroTags) {
          return child;
        }
      case SourceType.livePhoto:
        child = Obx(
          () => _currIndex.value == index && _videoController != null
              ? Viewer(
                  minScale: widget.minScale,
                  maxScale: widget.maxScale,
                  containerSize: _containerSize,
                  childSize: _containerSize,
                  onDragStart: _onDragStart,
                  onDragUpdate: _onDragUpdate,
                  onDragEnd: _onDragEnd,
                  doubleTapGestureRecognizer: _doubleTapGestureRecognizer,
                  horizontalDragGestureRecognizer:
                      _horizontalDragGestureRecognizer,
                  onChangePage: _onChangePage,
                  child: FittedBox(
                    child: SimpleVideo(
                      controller: _videoController!,
                      fill: Colors.transparent,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        );
    }
    if (widget.indexedHeroTags &&
        (widget.tag.isEmpty ||
            item.sourceType == SourceType.networkImage &&
                (item.previewImageProvider == null ||
                    (item.width ?? 0) <= 1 ||
                    (item.height ?? 0) <= 1))) {
      return child;
    }
    final hero = Hero(
      createRectTween: widget.indexedHeroTags
          ? (begin, end) => RectTween(begin: begin, end: end)
          : null,
      tag: widget.indexedHeroTags
          ? '${item.url}${widget.tag}$index'
          : '${item.url}${widget.tag}',
      flightShuttleBuilder:
          item.sourceType == SourceType.livePhoto || !widget.indexedHeroTags
          ? _legacyHeroFlightShuttleBuilder
          : (context, animation, direction, from, to) =>
                _heroFlightShuttleBuilder(
                  context,
                  animation,
                  direction,
                  from,
                  to,
                  index,
                ),
      child: child,
    );
    if (!widget.indexedHeroTags) return hero;
    return Obx(() => HeroMode(enabled: _currIndex.value == index, child: hero));
  }

  static const Duration _kTapDiff = Duration(milliseconds: 300);

  void _onTap() {
    if (_tapGestureRecognizer.timeStamp -
            _doubleTapGestureRecognizer.timeStamp <
        _kTapDiff) {
      return;
    }
    Get.back();
  }

  void _onLongPress() {
    final item = widget.sources[_currIndex.value];
    if (item.sourceType == .fileImage) return;
    HapticFeedback.mediumImpact();
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        clipBehavior: Clip.hardEdge,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          if (PlatformUtils.isMobile)
            DialogOption(
              onPressed: () {
                Get.back();
                ImageUtils.onShareImg(item.url);
              },
              child: const Text('分享', style: TextStyle(fontSize: 14)),
            ),
          DialogOption(
            onPressed: () {
              Get.back();
              Utils.copyText(item.url);
            },
            child: const Text('复制链接', style: TextStyle(fontSize: 14)),
          ),
          DialogOption(
            onPressed: () {
              Get.back();
              ImageUtils.downloadImg([item.url]);
            },
            child: const Text('保存图片', style: TextStyle(fontSize: 14)),
          ),
          if (PlatformUtils.isDesktop)
            DialogOption(
              onPressed: () {
                Get.back();
                PageUtils.launchURL(item.url);
              },
              child: const Text('网页打开', style: TextStyle(fontSize: 14)),
            ),
          if (widget.sources.length > 1)
            DialogOption(
              onPressed: () {
                Get.back();
                ImageUtils.downloadImg(
                  widget.sources.map((item) => item.url).toList(),
                );
              },
              child: const Text('保存全部图片', style: TextStyle(fontSize: 14)),
            ),
          if (item.sourceType == SourceType.livePhoto)
            DialogOption(
              onPressed: () {
                Get.back();
                ImageUtils.downloadLivePhoto(
                  url: item.url,
                  liveUrl: item.liveUrl!,
                  width: item.width!,
                  height: item.height!,
                );
              },
              child: Text(
                '保存${Platform.isIOS ? ' Live Photo' : '视频'}',
                style: const TextStyle(fontSize: 14),
              ),
            ),
        ],
      ),
    );
  }

  void _showDesktopMenu(TapUpDetails details) {
    final item = widget.sources[_currIndex.value];
    if (item.sourceType == .fileImage) return;
    showMenu(
      context: context,
      position: PageUtils.menuPosition(details.globalPosition),
      items: [
        PopupMenuItem(
          height: 42,
          onTap: () => ImageUtils.downloadImg([item.url]),
          child: const Text('保存图片', style: TextStyle(fontSize: 14)),
        ),
        PopupMenuItem(
          height: 42,
          onTap: () => Utils.copyText(item.url),
          child: const Text('复制链接', style: TextStyle(fontSize: 14)),
        ),
        PopupMenuItem(
          height: 42,
          onTap: () => PageUtils.launchURL(item.url),
          child: const Text('网页打开', style: TextStyle(fontSize: 14)),
        ),
        if (widget.sources.length > 1)
          PopupMenuItem(
            height: 42,
            onTap: () => ImageUtils.downloadImg(
              widget.sources.map((item) => item.url).toList(),
            ),
            child: const Text('保存全部图片', style: TextStyle(fontSize: 14)),
          ),
        if (item.sourceType == SourceType.livePhoto)
          PopupMenuItem(
            height: 42,
            onTap: () => ImageUtils.downloadLivePhoto(
              url: item.url,
              liveUrl: item.liveUrl!,
              width: item.width!,
              height: item.height!,
            ),
            child: const Text('保存视频', style: TextStyle(fontSize: 14)),
          ),
      ],
    );
  }

  Widget loadingBuilder(
    BuildContext context,
    Widget child,
    ImageChunkEvent? loadingProgress,
  ) {
    return Stack(
      fit: .expand,
      alignment: .center,
      clipBehavior: .none,
      children: [
        child,
        if (loadingProgress != null &&
            loadingProgress.expectedTotalBytes != null &&
            loadingProgress.cumulativeBytesLoaded !=
                loadingProgress.expectedTotalBytes)
          Center(
            child: LoadingIndicator(
              size: 39.4,
              progress:
                  loadingProgress.cumulativeBytesLoaded /
                  loadingProgress.expectedTotalBytes!,
            ),
          ),
      ],
    );
  }
}
