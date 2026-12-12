import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/pages/common/publish/publish_route.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showWatchLaterSheet(
  BuildContext context, {
  required double videoBottom,
  required bool allowVideoTouch,
  bool darkVideoPage = false,
  required Widget Function(ScrollController) buildPlaylist,
}) {
  final navigator = Navigator.of(context);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  return navigator.push<void>(
    _WatchLaterRoute(
      allowVideoTouch: allowVideoTouch,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240),
      pageBuilder: (context, animation, secondaryAnimation) {
        final sheet = _WatchLaterSheet(
          videoBottom: videoBottom,
          buildPlaylist: buildPlaylist,
        );
        return themes.wrap(
          darkVideoPage
              ? Theme(data: ThemeUtils.darkTheme, child: sheet)
              : sheet,
        );
      },
    ),
  );
}

class _WatchLaterRoute extends PublishRoute<void> {
  _WatchLaterRoute({
    required this.allowVideoTouch,
    required super.barrierLabel,
    required super.transitionDuration,
    required super.pageBuilder,
  }) : super(
         barrierDismissible: !allowVideoTouch,
         barrierColor: allowVideoTouch
             ? Colors.transparent
             : const Color(0x29000000),
       );

  final bool allowVideoTouch;

  @override
  Widget buildModalBarrier() =>
      allowVideoTouch ? const SizedBox.shrink() : super.buildModalBarrier();
}

class _WatchLaterSheet extends StatefulWidget {
  const _WatchLaterSheet({
    required this.videoBottom,
    required this.buildPlaylist,
  });

  final double videoBottom;
  final Widget Function(ScrollController) buildPlaylist;

  @override
  State<_WatchLaterSheet> createState() => _WatchLaterSheetState();
}

class _WatchLaterSheetState extends State<_WatchLaterSheet> {
  final _scrollController = ScrollController();
  double? _height;
  late double _dragHeight;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.viewPaddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight = constraints.maxHeight - topInset;
        final minHeight = (100 + MediaQuery.viewPaddingOf(context).bottom)
            .clamp(0.0, maxHeight);
        final initialHeight = (constraints.maxHeight - widget.videoBottom)
            .clamp(minHeight, maxHeight);
        final height = (_height ?? initialHeight).clamp(minHeight, maxHeight);

        return Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: constraints.maxWidth.clamp(0.0, 640.0),
            height: height,
            child: WeekoSheetSurface(
              showHandle: false,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    children: [
                      const WeekoSheetHandle(),
                      Expanded(child: widget.buildPlaylist(_scrollController)),
                    ],
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: 104,
                      height: WeekoStyle.minActionHeight,
                      child: Semantics(
                        label: '拖动调整播放列表高度',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragStart: (_) => _dragHeight = height,
                          onVerticalDragUpdate: (details) {
                            _dragHeight = (_dragHeight - details.delta.dy)
                                .clamp(minHeight - 28, maxHeight);
                            if (_dragHeight <= minHeight - 28) {
                              // Remove the route once even if the pointer
                              // continues moving during its exit transition.
                              if (ModalRoute.of(context)!.isCurrent) {
                                Navigator.of(context).pop();
                              }
                            } else {
                              setState(() => _height = _dragHeight);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
