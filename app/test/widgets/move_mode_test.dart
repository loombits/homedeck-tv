import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/layout_state.dart';

import '../helpers/fakes.dart';

void main() {
  const hint = 'Use the arrows to move. Press OK or Back to drop.';

  HomeHarness harness(WidgetTester tester, {List<String> dock = const ['a1', 'a2', 'a3']}) {
    final grid = ['g1', 'g2', 'g3'];
    return HomeHarness(
      tester,
      apps: [
        for (final p in [...dock, ...grid]) app(p),
      ],
      layout: LayoutState(dock: dock, order: grid),
    );
  }

  /// Menu → Move (the first option).
  Future<void> pickUp(HomeHarness home) async {
    await home.press(LogicalKeyboardKey.contextMenu);
    await home.press(LogicalKeyboardKey.select);
  }

  testWidgets('pick up, move along the dock, drop with OK: order saved', (tester) async {
    final home = harness(tester);
    await home.pump();
    await pickUp(home);
    expect(find.text(hint), findsOneWidget);
    expect(home.lifted, 'a1');

    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowRight); // blocked by the gear
    expect(home.store.saves, 0);

    await home.press(LogicalKeyboardKey.select);
    expect(find.text(hint), findsNothing);
    expect(home.lifted, isNull);
    expect(home.store.saved.dock, ['a2', 'a3', 'a1']);
    expect(home.focused, 'a1');
  });

  testWidgets('move from the dock into the grid and back down a row, drop with Back', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowRight); // a2
    await pickUp(home);
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(home.lifted, 'a2');

    await home.press(LogicalKeyboardKey.goBack);
    expect(home.store.saved.dock, ['a1', 'a3']);
    expect(home.store.saved.order, ['g1', 'a2', 'g2', 'g3']);
    expect(home.focused, 'a2');
  });

  testWidgets('moving up into a full dock is refused with a message', (tester) async {
    final home = harness(tester, dock: [for (var i = 0; i < 8; i++) 'd$i']);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowDown); // g1
    await pickUp(home);
    await home.press(LogicalKeyboardKey.arrowUp);
    expect(find.text('Dock is full'), findsOneWidget);
    await home.press(LogicalKeyboardKey.select);
    expect(home.store.saves, 0); // nothing changed, nothing written
    expect(home.focused, 'g1');
  });

  testWidgets('Home drops the tile, saves, and highlights the dock', (tester) async {
    final home = harness(tester);
    await home.pump();
    await pickUp(home);
    await home.press(LogicalKeyboardKey.arrowRight);
    home.channel.pressHome();
    await home.settle();
    expect(find.text(hint), findsNothing);
    expect(home.store.saved.dock, ['a2', 'a1', 'a3']);
    expect(home.focused, 'a1');
  });
}
