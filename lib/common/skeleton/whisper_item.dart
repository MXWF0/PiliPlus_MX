import 'package:PiliPlus/common/skeleton/skeleton.dart';
import 'package:material_ui/material_ui.dart';

class WhisperItemSkeleton extends StatelessWidget {
  const WhisperItemSkeleton({super.key, this.shimmer = true});
  final bool shimmer;

  @override
  Widget build(BuildContext context) {
    final color = ColorScheme.of(context).onInverseSurface;
    // Share one shimmer across the visible rows during the route transition.
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final rows = CustomPaint(
          size: Size(
            constraints.crossAxisExtent,
            constraints.viewportMainAxisExtent,
          ),
          painter: _WhisperRows(color),
        );
        return SliverToBoxAdapter(
          child: shimmer && !MediaQuery.disableAnimationsOf(context)
              ? Skeleton(child: rows)
              : rows,
        );
      },
    );
  }
}

class _WhisperRows extends CustomPainter {
  const _WhisperRows(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (double y = 36; y + 23 <= size.height; y += 72) {
      canvas
        ..drawCircle(Offset(38, y), 22.5, paint)
        ..drawRect(Rect.fromLTWH(76, y - 15, size.width * .27, 11), paint)
        ..drawRect(Rect.fromLTWH(76, y + 5, size.width * .38, 11), paint)
        ..drawRect(Rect.fromLTWH(size.width - 66, y - 15, 50, 11), paint);
    }
  }

  @override
  bool shouldRepaint(_WhisperRows oldDelegate) => color != oldDelegate.color;
}
