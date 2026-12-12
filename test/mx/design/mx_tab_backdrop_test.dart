import 'package:PiliPlus/mx/design/mx_tab_backdrop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('swipe and reversal blend the visible tabs until they settle', (
    tester,
  ) async {
    final tabs = TabController(length: 2, vsync: tester);
    addTearDown(tabs.dispose);
    double backdrop() =>
        tabBackdropProgress(tabs, (index) => index == 0 ? 1 : 0);

    expect(backdrop(), 1);
    tabs.offset = .4;
    expect(backdrop(), closeTo(.6, .001));
    tabs.offset = .2;
    expect(backdrop(), closeTo(.8, .001));
    tabs.index = 1;
    expect(backdrop(), 0);
    tabs.offset = -.7;
    expect(backdrop(), closeTo(.7, .001));
    tabs.index = 0;
    expect(backdrop(), 1);
  });

  testWidgets('distant taps blend only the source and the destination', (
    tester,
  ) async {
    final tabs = TabController(length: 5, vsync: tester);
    addTearDown(tabs.dispose);
    double backdrop() =>
        tabBackdropProgress(tabs, (index) => index == 4 ? 0 : 1);
    tabs.animateTo(
      4,
      duration: const Duration(milliseconds: 400),
      curve: Curves.linear,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(backdrop(), closeTo(.5, .001));
    await tester.pumpAndSettle();
    expect(backdrop(), 0);
  });
}
