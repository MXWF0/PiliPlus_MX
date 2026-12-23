import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Paint-only feedback. Leave the gesture arena, semantics and activation to
/// the actual button/switch, including when a scroll wins the gesture.
class MxPressMotion extends StatefulWidget {
  const MxPressMotion({
    super.key,
    required this.child,
    this.enabled = true,
    this.depth = .06,
    this.toggle,
  });

  final Widget child;
  final bool enabled;
  final double depth;
  final bool? toggle;

  @override
  State<MxPressMotion> createState() => _MxPressMotionState();
}

class _MxPressMotionState extends State<MxPressMotion>
    with SingleTickerProviderStateMixin {
  late final _pressure = AnimationController.unbounded(vsync: this);
  int? _pointer;
  Offset _contact = Offset.zero;
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (_reduce) _reset();
  }

  @override
  void didUpdateWidget(MxPressMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _reset();
    } else if (!_reduce && widget.toggle != oldWidget.toggle) {
      // Also respond to row taps and keyboard activation, without replacing
      // the switch's own thumb drag and color animations.
      _spring(0, impulse: -17);
    }
  }

  void _reset() {
    _pointer = null;
    _pressure.value = 0;
  }

  void _spring(double target, {double impulse = 0}) {
    _pressure.animateWith(
      SpringSimulation(
        target == 1
            ? const SpringDescription(mass: 1, stiffness: 1350, damping: 64)
            : const SpringDescription(mass: 1, stiffness: 700, damping: 34),
        _pressure.value,
        target,
        (_pressure.velocity + impulse).clamp(-30.0, 30.0),
        snapToEnd: true,
      ),
    );
  }

  void _release(PointerEvent event) {
    if (_pointer != event.pointer) return;
    _pointer = null;
    _spring(0);
  }

  @override
  void dispose() {
    // A pointer's hit-test path can outlive a button removed mid-gesture.
    _pointer = null;
    _pressure.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (event) {
        if (!widget.enabled || _reduce || _pointer != null) return;
        _pointer = event.pointer;
        final size = context.size!;
        _contact = event.localPosition - size.center(Offset.zero);
        _spring(1);
      },
      onPointerMove: (event) {
        if (_pointer == event.pointer &&
            !(Offset.zero & context.size!)
                .inflate(6)
                .contains(event.localPosition)) {
          _release(event);
        }
      },
      onPointerUp: _release,
      onPointerCancel: _release,
      child: AnimatedBuilder(
        animation: _pressure,
        builder: (context, child) {
          final d = widget.depth * _pressure.value.clamp(-.6, 1.12);
          // Bias compression towards the contact, without moving hit targets.
          return Transform.scale(
            origin: widget.toggle == null ? _contact * .55 : null,
            scaleX: 1 - d,
            scaleY: 1 - d * (widget.toggle == null ? 1 : .52),
            transformHitTests: false,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}
