import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart' show TabController;

/// Matches the backdrop to the visible pages while the tab strip moves.
double tabBackdropProgress(TabController controller, double Function(int) at) {
  final position = controller.animation!.value.clamp(
    0.0,
    controller.length - 1.0,
  );
  if (controller.indexIsChanging) {
    // When tapping a distant tab, TabBarView moves only the two endpoints.
    final from = controller.previousIndex;
    final to = controller.index;
    final fraction = ((position - from) / (to - from)).clamp(0.0, 1.0);
    return lerpDouble(at(from), at(to), fraction)!;
  }
  final from = position.floor();
  return lerpDouble(at(from), at(position.ceil()), position - from)!;
}
