import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:material_ui/material_ui.dart';

/// Supplies the playable controls to the existing video header.
class FullscreenTopControls extends InheritedWidget {
  const FullscreenTopControls({
    super.key,
    required this.right,
    required super.child,
  });

  final List<Widget> right;

  static FullscreenTopControls? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FullscreenTopControls>();

  @override
  bool updateShouldNotify(FullscreenTopControls oldWidget) =>
      right != oldWidget.right;
}

class FullscreenDeviceStatus extends StatelessWidget {
  const FullscreenDeviceStatus({super.key, required this.time, this.battery});

  final String time;
  final int? battery;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: const TextStyle(
      color: Colors.white,
      fontSize: 12,
      height: 1.15,
      fontFeatures: [FontFeature.tabularFigures()],
      shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
    ),
    child: Column(
      mainAxisSize: .min,
      spacing: 2,
      children: [
        Text(time),
        if (battery case final level?)
          Row(
            mainAxisSize: .min,
            spacing: 3,
            children: [
              RotatedBox(
                quarterTurns: 1,
                child: Icon(
                  level <= 15 ? Icons.battery_alert : Icons.battery_std,
                  color: level <= 15 ? Colors.orangeAccent : Colors.white,
                  size: 14,
                ),
              ),
              Text('$level%', style: const TextStyle(fontSize: 11)),
            ],
          ),
      ],
    ),
  );
}

class FullscreenTopBar extends StatelessWidget {
  const FullscreenTopBar({
    super.key,
    required this.back,
    required this.more,
    required this.title,
    this.status,
    required this.left,
    required this.right,
  });

  final Widget back;
  final Widget more;
  final Widget? title;
  final Widget? status;
  final List<Widget> left;
  final List<Widget> right;

  static const buttonWidth = 44.0;

  @override
  Widget build(BuildContext context) => ViewSafeArea(
    top: true,
    left: false,
    right: false,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final fixed = math.min(buttonWidth, constraints.maxWidth / 2);
        final middle = constraints.maxWidth - fixed * 2;
        final leftWidth = math.min(middle * .25, left.length * buttonWidth);
        final statusWidth = status == null ? 0.0 : math.min(54.0, middle * .25);
        final remaining = middle - leftWidth - statusWidth;
        // Scroll only when the actions would squeeze out the title.
        final rightWidth = title == null
            ? remaining
            : remaining - math.min(144.0, remaining * .36);
        return Row(
          children: [
            SizedBox(width: fixed, height: buttonWidth, child: back),
            _lane(left, width: leftWidth, reverse: false),
            Expanded(
              child: ClipRect(
                child: Align(alignment: .centerLeft, child: title),
              ),
            ),
            _lane(right, width: rightWidth, reverse: true),
            if (status != null)
              SizedBox(
                width: statusWidth,
                height: buttonWidth,
                child: FittedBox(fit: BoxFit.scaleDown, child: status),
              ),
            SizedBox(width: fixed, height: buttonWidth, child: more),
          ],
        );
      },
    ),
  );

  Widget _lane(
    List<Widget> buttons, {
    required double width,
    required bool reverse,
  }) {
    if (buttons.isEmpty || width <= 0) return const SizedBox.shrink();
    return Semantics(
      label: reverse ? '顶部右侧控件，可横向滑动' : '顶部左侧控件，可横向滑动',
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width, maxHeight: buttonWidth),
        child: SingleChildScrollView(
          key: PageStorageKey(
            reverse ? 'fullscreen-top-right' : 'fullscreen-top-left',
          ),
          scrollDirection: .horizontal,
          reverse: reverse,
          child: Row(
            children: [
              for (final button in reverse ? buttons.reversed : buttons)
                Center(child: button),
            ],
          ),
        ),
      ),
    );
  }
}
