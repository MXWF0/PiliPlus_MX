import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/motion/cover_motion.dart';
import 'package:PiliPlus/common/widgets/motion/settle_curve.dart';
import 'package:PiliPlus/router/search_expansion.dart';
import 'package:PiliPlus/mx/appearance/main_wallpaper.dart';

import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:get/get_navigation/src/routes/get_transition_mixin.dart';
import 'package:material_ui/material_ui.dart';

/// The shared GetX hook snapshots the choice for each new route. Changing the
/// setting cannot change the exit animation of a page already on the stack.
abstract final class LayeredPageTransitions {
  static void install() {
    GetPageRouteTransitionMixin.underlayTransitionAllowed = (route) =>
        route.settings.name == '/' || supports(route.settings.name);
    GetPageRouteTransitionMixin.pageTransitionsBuilder = (route) {
      final transition = _transition(route);
      if (route.settings.name == '/') return transition;
      return _PageWithBackground(transition);
    };
  }

  static PageTransitionsBuilder? _transition(PageRoute<dynamic> route) {
    final path = route.settings.name?.split('?').first;
    if (path == '/search' || path == '/settingsSearch') {
      switch (route.settings.arguments) {
        case SearchOpening.immediate:
          return const SearchExpansionTransitionsBuilder(immediate: true);
        case SearchExpansion():
          return SearchExpansionTransitionsBuilder(staged: path == '/search');
      }
    }
    if (route.settings.arguments case final Map args
        when args['coverTransition'] is CoverTransitionData) {
      return CoverPageTransitionsBuilder(
        fadeContent: args.containsKey('folder'),
      );
    }
    if (!(Pref.layeredPageTransition || Pref.coverPageTransition) ||
        (path != '/' && !supports(route.settings.name))) {
      return null;
    }
    return LayeredPageTransitionsBuilder(snapshotFeed: path == '/whisper');
  }

  // All ordinary GetPageRoutes participate, including Get.to's generated names
  // and anonymous selection routes. Media/WebView page entry participates;
  // their internal fullscreen/history handling stays with the existing page.
  static bool supports(String? name) {
    final path = name == null ? null : Uri.parse(name).path;
    return !const {
      '/',
      '/home',
      '/hot',
      '/FullScreenSc',
    }.contains(path);
  }
}

// GetX also calls the destination transition to paint the previous page.
// Resolve the background from the route being painted, never the top route.
class _PageWithBackground extends PageTransitionsBuilder {
  const _PageWithBackground(this.transition);
  final PageTransitionsBuilder? transition;

  @override
  Duration get transitionDuration =>
      transition?.transitionDuration ?? const Duration(milliseconds: 300);
  @override
  Duration get reverseTransitionDuration =>
      transition?.reverseTransitionDuration ?? transitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final path = route.settings.name?.split('?').first;
    final page = path == '/'
        ? child
        : PageBackground(
            page: MainWallpaper.pageKey(path),
            child: child,
          );
    return transition?.buildTransitions(
          route,
          context,
          animation,
          secondaryAnimation,
          page,
        ) ??
        GetPageRouteTransitionMixin.buildPageTransitions(
          route,
          context,
          animation,
          secondaryAnimation,
          page,
        );
  }
}

class LayeredPageTransitionsBuilder extends PageTransitionsBuilder {
  const LayeredPageTransitionsBuilder({this.snapshotFeed = false});
  final bool snapshotFeed;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => MediaQuery.disableAnimationsOf(context)
      ? ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 1),
          child: child,
        )
      : LayeredPageTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          blur: Pref.advancedMaterials,
          liquid: Pref.advancedMaterials && Pref.liquidGlass,
          linear: route.popGestureInProgress,
          root: route.settings.name == '/',
          child: route.settings.name == '/'
              ? _TransitionFeed(
                  animation: secondaryAnimation,
                  enabled:
                      snapshotFeed &&
                      !(Pref.advancedMaterials && Pref.liquidGlass),
                  child: child,
                )
              : child,
        );
}

// Keep this wrapper mounted when the inbox's delegated builder goes away.
// Rasterize only non-liquid inbox transitions: an offscreen root snapshot
// changes the sample origin of live lenses (including the navigation bar).
// With snapshotting disabled, SnapshotWidget paints its original child live.
class _TransitionFeed extends StatefulWidget {
  const _TransitionFeed({
    required this.animation,
    required this.enabled,
    required this.child,
  });
  final Animation<double> animation;
  final bool enabled;
  final Widget child;
  @override
  State<_TransitionFeed> createState() => _TransitionFeedState();
}

class _TransitionFeedState extends State<_TransitionFeed> {
  final controller = SnapshotController();

  void _sync(AnimationStatus status) {
    controller.allowSnapshotting = widget.enabled && status.isAnimating;
  }

  @override
  void initState() {
    super.initState();
    _sync(widget.animation.status);
    widget.animation.addStatusListener(_sync);
  }

  @override
  void didUpdateWidget(_TransitionFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_sync);
      widget.animation.addStatusListener(_sync);
    }
    _sync(widget.animation.status);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_sync);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SnapshotWidget(
    mode: SnapshotMode.permissive,
    controller: controller,
    child: widget.child,
  );
}

class LayeredPageTransition extends StatefulWidget {
  const LayeredPageTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.blur,
    this.liquid = false,
    this.root = false,
    required this.linear,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final bool blur;
  final bool liquid;
  final bool root;
  final bool linear;
  final Widget child;

  @override
  State<LayeredPageTransition> createState() => _LayeredPageTransitionState();
}

class _LayeredPageTransitionState extends State<LayeredPageTransition> {
  late CurvedAnimation _incoming;
  late CurvedAnimation _outgoing;
  final _entry = _GestureProgress();
  final _exit = _GestureProgress();

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  void _initAnimations() {
    // CurvedAnimation keeps its direction across an interrupted animation,
    // avoiding a position jump when a push is immediately reversed.
    const curve = SettleCurve();
    _incoming = CurvedAnimation(
      parent: widget.animation,
      curve: curve,
      reverseCurve: curve.flipped,
    );
    _outgoing = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: curve,
      reverseCurve: curve.flipped,
    );
  }

  @override
  void didUpdateWidget(LayeredPageTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.linear || widget.animation != oldWidget.animation) {
      _entry.reset();
    }
    if (!widget.linear ||
        widget.secondaryAnimation != oldWidget.secondaryAnimation) {
      _exit.reset();
    }
    if (oldWidget.animation != widget.animation ||
        oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      _incoming.dispose();
      _outgoing.dispose();
      _initAnimations();
    }
  }

  @override
  void dispose() {
    _incoming.dispose();
    _outgoing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedBuilder(
      animation: Listenable.merge([_incoming, _outgoing]),
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 1),
        child: widget.child,
      ),
      builder: (context, child) {
        // Keep the root wrapper mounted after the next route disappears.
        // Its initial route animation must not slide the home page in.
        final entering = widget.root
            ? 1.0
            : widget.linear
            ? _entry.track(widget.animation)
            : _incoming.value;
        final leaving = widget.linear
            ? _exit.track(widget.secondaryAnimation)
            : _outgoing.value;
        // Move the whole underlay, including its lenses. Keep the live
        // glass out of an offscreen ImageFiltered ancestor below.
        final parallax = .2 * leaving;
        Widget page = child!;
        if (widget.liquid) {
          // Blur the finished page. An ImageFiltered ancestor puts live
          // lenses in an offscreen pass with a different sample origin.
          final obscured = Curves.easeInOut.transform(leaving);
          page = Stack(
            fit: StackFit.expand,
            children: [
              child,
              if (leaving > 0 && leaving < 1)
                IgnorePointer(
                  child: ClipRect(
                    clipper: _ExposedPageClip(leaving, parallax),
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(
                        sigmaX: 4 * obscured,
                        sigmaY: 4 * obscured,
                        tileMode: ui.TileMode.clamp,
                      ),
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: .07 * obscured),
                      ),
                    ),
                  ),
                ),
            ],
          );
        } else if (leaving > 0) {
          if (widget.blur) {
            page = ImageFiltered(
              enabled: leaving < 1,
              imageFilter: ui.ImageFilter.blur(
                sigmaX: 6 * leaving,
                sigmaY: 6 * leaving,
                tileMode: ui.TileMode.clamp,
              ),
              child: page,
            );
          }
          page = Stack(
            fit: StackFit.expand,
            children: [
              page,
              IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: .18 * leaving),
                ),
              ),
            ],
          );
        }
        return FractionalTranslation(
          translation: Offset(1 - entering - parallax, 0),
          child: page,
        );
      },
    ),
  );
}

// Convert the visible screen strip back into the underlay’s coordinates.
class _ExposedPageClip extends CustomClipper<Rect> {
  const _ExposedPageClip(this.progress, this.parallax);
  final double parallax;
  final double progress;
  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    size.width * parallax,
    0,
    size.width * (1 - progress + parallax),
    size.height,
  );

  @override
  bool shouldReclip(_ExposedPageClip oldClipper) =>
      oldClipper.progress != progress || oldClipper.parallax != parallax;
}

// Android's Flutter 3.50 predictive-back commit restarts reverse() from 1.
// Map only the remaining distance, from the last *painted* drag position.
// Cancellation stays linear: Flutter already forwards from the current value.
class _GestureProgress {
  double _last = 1;
  double? _release;

  void reset() {
    _last = 1;
    _release = null;
  }

  double track(Animation<double> animation) {
    if (animation.status != AnimationStatus.reverse) {
      _release = null;
      return _last = animation.value;
    }
    final start = _release ??= _last;
    return start * (1 - const SettleCurve().transform(1 - animation.value));
  }
}
