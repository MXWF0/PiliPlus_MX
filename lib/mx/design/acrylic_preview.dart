import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/common/widgets/floating_navigation_bar.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:material_ui/material_ui.dart';

class MxAcrylicPreview extends StatelessWidget {
  const MxAcrylicPreview({
    super.key,
    required this.enabled,
    required this.opacity,
    required this.blur,
  });

  final bool enabled;
  final double opacity;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Theme(
      data: theme.copyWith(
        extensions: [
          ...theme.extensions.values,
          AdvancedMaterials.theme(
            scheme,
            enabled: enabled,
            opacitySetting: opacity,
            blurRadius: blur,
          ),
        ],
      ),
      child: ExcludeSemantics(
        child: _PreviewScene(
          child: Align(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ClipPath(
                clipper: const ShapeBorderClipper(
                  shape: G2ShapeBorder(radius: WeekoStyle.smallCardRadius),
                ),
                child: SizedBox(
                  height: 160,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: scheme.surface),
                      const _Pattern(),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: MediaQuery.removeViewPadding(
                          context: context,
                          removeBottom: true,
                          child: FloatingNavigationBar(
                            destinations: [
                              for (final item in [
                                NavigationBarType.home,
                                NavigationBarType.dynamics,
                                NavigationBarType.mine,
                              ])
                                FloatingNavigationDestination(
                                  label: item.label,
                                  icon: item.icon,
                                  selectedIcon: item.selectIcon,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewScene extends StatefulWidget {
  const _PreviewScene({required this.child});
  final Widget child;
  @override
  State<_PreviewScene> createState() => _PreviewSceneState();
}

class _PreviewSceneState extends State<_PreviewScene> {
  final shift = ValueNotifier(0.0);
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onHorizontalDragUpdate: (event) => shift.value += event.delta.dx,
    child: widget.child,
  );
  @override
  void dispose() {
    shift.dispose();
    super.dispose();
  }
}

class _Pattern extends StatelessWidget {
  const _Pattern();
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _OpticalChart(
      context.findAncestorStateOfType<_PreviewSceneState>()!.shift,
    ),
  );
}

class _OpticalChart extends CustomPainter {
  _OpticalChart(this.shift) : super(repaint: shift);
  final ValueNotifier<double> shift;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff253457), Color(0xff437ab8), Color(0xff8acdd1)],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
    paint
      ..shader = null
      ..color = const Color(0x60ffffff)
      ..strokeWidth = 7;
    for (double x = shift.value % 26 - 104; x < size.width; x += 26) {
      canvas.drawLine(Offset(x, 0), Offset(x + 76, size.height), paint);
    }
    final center = Offset(
      (size.width * .7 + shift.value) % (size.width + 160),
      100,
    );
    for (final c in [center, center - Offset(size.width + 160, 0)]) {
      canvas
        ..drawCircle(
          c,
          76,
          paint
            ..style = PaintingStyle.fill
            ..color = const Color(0xffff845f),
        )
        ..drawCircle(
          c,
          53,
          paint
            ..style = PaintingStyle.stroke
            ..color = const Color(0xffffebbe),
        );
    }
  }

  @override
  bool shouldRepaint(_OpticalChart oldDelegate) => oldDelegate.shift != shift;
}
