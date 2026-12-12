import 'package:material_ui/material_ui.dart';

/// A short entrance that leaves the notice's layout and backdrop intact.
class MxNoticeEntrance extends StatelessWidget {
  const MxNoticeEntrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 10, end: 0),
      duration: const Duration(milliseconds: 210),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, offset, child) => Transform.translate(
        offset: Offset(0, offset),
        child: child,
      ),
    );
  }
}
