import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

/// Keeps visited destinations mounted and slides only the two on screen.
class MxDestinationView<T extends Object> extends StatefulWidget {
  const MxDestinationView({
    super.key,
    required this.destinations,
    required this.selected,
    required this.builder,
    this.axis = Axis.horizontal,
    this.animate = true,
  });

  final List<T> destinations;
  final T selected;
  final Widget Function(BuildContext context, T destination) builder;
  final Axis axis;
  final bool animate;

  @override
  State<MxDestinationView<T>> createState() => _MxDestinationViewState<T>();
}

class _MxDestinationViewState<T extends Object>
    extends State<MxDestinationView<T>>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 260);
  static const _travel = Cubic(.24, .23, .26, 1);
  late final AnimationController _motion;
  late final Set<T> _visited;
  T? _outgoing;
  double _incomingStart = 0;
  double _direction = 0;

  @override
  void initState() {
    super.initState();
    _visited = {widget.selected};
    _motion = AnimationController(vsync: this, value: 1)
      ..addStatusListener((status) {
        if (status.isCompleted && _outgoing != null) {
          setState(() => _outgoing = null);
        }
      });
  }

  @override
  void didUpdateWidget(MxDestinationView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visited
      ..retainAll(widget.destinations)
      ..add(widget.selected);
    if (!widget.animate ||
        oldWidget.axis != widget.axis ||
        !listEquals(oldWidget.destinations, widget.destinations)) {
      _outgoing = null;
      _motion.stop();
      return;
    }
    if (oldWidget.selected == widget.selected) return;

    final direction = widget.destinations
        .indexOf(widget.selected)
        .compareTo(widget.destinations.indexOf(oldWidget.selected));
    final selectedOffset = _outgoing == null
        ? 0.0
        : _incomingStart * (1 - _travel.transform(_motion.value));
    var outgoing = oldWidget.selected;
    var offset = selectedOffset;
    // On a new tap mid-slide, use the page already covering the trailing
    // edge. This keeps the two tiles adjacent even if the target changes.
    if (_outgoing case final previous? when selectedOffset * direction > 0) {
      outgoing = previous;
      offset -= _direction;
    }
    _outgoing = outgoing;
    _direction = direction.toDouble();
    _incomingStart = offset + _direction;
    final duration = _duration * _incomingStart.abs();
    if (duration == Duration.zero) {
      _outgoing = null;
      _motion.stop();
      return;
    }
    _motion
      ..duration = duration
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  Offset _offset(double distance) => widget.axis == Axis.horizontal
      ? Offset(distance, 0)
      : Offset(0, distance);

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Stack(
      fit: StackFit.expand,
      children: [
        for (final destination in widget.destinations)
          if (_visited.contains(destination)) _buildPage(context, destination),
      ],
    ),
  );

  Widget _buildPage(BuildContext context, T destination) {
    final active = destination == widget.selected;
    final visible = active || destination == _outgoing;
    Widget page = TickerMode(
      enabled: active,
      child: ExcludeFocus(
        excluding: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: IgnorePointer(
            ignoring: !active,
            child: widget.builder(context, destination),
          ),
        ),
      ),
    );
    // Keep the slide wrapper in place so completed and interrupted moves
    // leave the destination's element and its inner scroll controllers intact.
    final start = visible && _outgoing != null
        ? _incomingStart - (active ? 0 : _direction)
        : 0.0;
    final end = visible && !active ? -_direction : 0.0;
    page = SlideTransition(
      position: start == end
          ? AlwaysStoppedAnimation(_offset(end))
          : _motion.drive(
              Tween(
                begin: _offset(start),
                end: _offset(end),
              ).chain(CurveTween(curve: _travel)),
            ),
      child: RepaintBoundary(child: page),
    );
    return Offstage(
      key: ValueKey(destination),
      offstage: !visible,
      child: page,
    );
  }
}
