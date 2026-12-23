import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_popover_menu.dart';
import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/pages/setting/widgets/switch_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _scale(WidgetTester tester) => tester
    .widget<Transform>(
      find
          .descendant(
            of: find.byType(MxPressMotion),
            matching: find.byType(Transform),
          )
          .first,
    )
    .transform
    .entry(0, 0);

void main() {
  testWidgets('cancelling an island restores scale without activation', (
    tester,
  ) async {
    var clicks = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: MxCircleIsland(
              icon: const Icon(Icons.add),
              onPressed: () => clicks++,
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.add)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final pressed = _scale(tester);
    expect(pressed, lessThan(.98));
    await gesture.cancel();
    await tester.pump();
    expect(_scale(tester), closeTo(pressed, .001));
    await tester.pumpAndSettle();
    expect(_scale(tester), 1);
    expect(clicks, 0);
  });

  testWidgets('off-centre pressure keeps the touched edge nearer the finger', (
    tester,
  ) async {
    const box = SizedBox(width: 120, height: 48);
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: MxPressMotion(
            child: ColoredBox(color: Colors.blue, child: box),
          ),
        ),
      ),
    );
    final target = find.byWidget(box);
    final centre = tester.getCenter(target);
    final finger = await tester.startGesture(centre.translate(45, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getCenter(target).dx, greaterThan(centre.dx));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(tester.getCenter(target), centre);
  });

  testWidgets('switch row change rebounds and respects reduced motion', (
    tester,
  ) async {
    Widget panel(bool value, bool reduced) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Scaffold(
          body: SettingsSwitchRow(title: '切换', value: value, onChanged: (_) {}),
        ),
      ),
    );
    await tester.pumpWidget(panel(false, false));
    await tester.pumpWidget(panel(true, false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 48));
    expect(_scale(tester), greaterThan(1));
    await tester.pumpWidget(panel(false, true));
    expect(_scale(tester), 1);
    await tester.pumpAndSettle();
    expect(_scale(tester), 1);
    final context = tester.element(find.byType(SettingsSwitchRow));
    expect(WeekoStyle.sheetMotion(context).duration, Duration.zero);
    expect(WeekoStyle.dialogMotion(context).duration, Duration.zero);
  });

  testWidgets('interrupting a menu keeps its painted anchor continuous', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('anchor'))),
    );
    final context = tester.element(find.text('anchor'));
    showMxPopoverMenu<int>(
      context: context,
      anchor: const Offset(300, 200),
      items: const [MxMenuOption(value: 1, label: 'menu')],
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 95));
    final start = tester.getTopLeft(find.text('menu'));
    Navigator.of(context).pop();
    await tester.pump();
    final end = tester.getTopLeft(find.text('menu'));
    expect((end - start).distance, lessThan(.2));
    await tester.pumpAndSettle();
    expect(find.text('menu'), findsNothing);
  });
}
