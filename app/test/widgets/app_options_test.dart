import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/features/app_menu/app_options_menu.dart';
import 'package:homedeck/ui/focus_pill.dart';

import '../helpers/fakes.dart';

void main() {
  HomeHarness harness(WidgetTester tester, {List<String> dock = const ['a1', 'a2'], bool systemGrid = false}) {
    final grid = ['g1', 'g2', 'g3'];
    return HomeHarness(
      tester,
      apps: [
        for (final p in dock) app(p),
        for (final p in grid) app(p, isSystem: systemGrid),
      ],
      layout: LayoutState(dock: dock, order: grid),
    );
  }

  FocusPill pill(WidgetTester tester, String label) => tester.widget<FocusPill>(find.widgetWithText(FocusPill, label));

  testWidgets('long-press OK opens the menu for that app; Back closes it without doing anything', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.longPressOk();
    expect(find.byType(AppOptionsMenu), findsOneWidget);
    expect(find.text('a1'), findsWidgets);
    expect(find.text('Remove from favourites'), findsOneWidget);
    expect(home.channel.launched, isEmpty);

    await home.press(LogicalKeyboardKey.goBack);
    expect(find.byType(AppOptionsMenu), findsNothing);
    expect(home.store.saves, 0);
    expect(home.focused, 'a1');
  });

  testWidgets('a held OK that the remote repeats before 0.6 s still opens the menu, not the app', (tester) async {
    final home = harness(tester);
    await home.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select, platform: 'android');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.select, platform: 'android');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select, platform: 'android');
    await home.settle();
    expect(find.byType(AppOptionsMenu), findsOneWidget);
    expect(home.channel.launched, isEmpty);
  });

  testWidgets('Menu key opens the menu; Uninstall is offered only for apps that are not system apps', (tester) async {
    final home = harness(tester, systemGrid: true);
    await home.pump();
    await home.press(LogicalKeyboardKey.contextMenu);
    expect(find.text('Uninstall'), findsOneWidget);
    await home.press(LogicalKeyboardKey.goBack);

    await home.press(LogicalKeyboardKey.arrowDown); // g1, a system app
    await home.press(LogicalKeyboardKey.contextMenu);
    expect(find.text('Add to favourites'), findsOneWidget);
    expect(find.text('Uninstall'), findsNothing);
  });

  testWidgets('the gear has no options menu', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowRight);
    expect(home.focused, 'gear');
    await home.press(LogicalKeyboardKey.contextMenu);
    expect(find.byType(AppOptionsMenu), findsNothing);
  });

  testWidgets('Add to favourites is greyed out with a reason when the dock is full', (tester) async {
    final home = harness(tester, dock: [for (var i = 0; i < 8; i++) 'd$i']);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowDown);
    await home.press(LogicalKeyboardKey.contextMenu);
    expect(pill(tester, 'Add to favourites').enabled, isFalse);
    expect(find.text('Dock is full (8 apps)'), findsOneWidget);

    // Down skips the greyed-out option.
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(pill(tester, 'Hide').focused, isTrue);
  });

  testWidgets('Add to favourites pins the app; the highlight stays in the grid', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowDown); // g1
    await home.press(LogicalKeyboardKey.contextMenu);
    await home.press(LogicalKeyboardKey.arrowDown);
    await home.press(LogicalKeyboardKey.select);
    expect(home.store.saved.dock, ['a1', 'a2', 'g1']);
    expect(home.store.saved.order, ['g2', 'g3']);
    expect(home.focused, 'g2');
  });

  testWidgets('Hide removes the tile and confirms', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.contextMenu);
    await home.press(LogicalKeyboardKey.arrowDown);
    await home.press(LogicalKeyboardKey.arrowDown);
    await home.press(LogicalKeyboardKey.select);
    expect(home.store.saved.hidden, ['a1']);
    expect(find.text('a1 hidden. Unhide it in Settings.'), findsOneWidget);
    expect(home.focused, 'a2');
  });

  testWidgets('App info that the TV does not offer shows a message; Uninstall asks the TV', (tester) async {
    final home = harness(tester);
    await home.pump();
    home.channel.appInfoResult = false;
    await home.press(LogicalKeyboardKey.contextMenu);
    for (var i = 0; i < 3; i++) {
      await home.press(LogicalKeyboardKey.arrowDown);
    }
    await home.press(LogicalKeyboardKey.select);
    expect(find.text('Not available on this TV'), findsOneWidget);

    await home.press(LogicalKeyboardKey.contextMenu);
    for (var i = 0; i < 4; i++) {
      await home.press(LogicalKeyboardKey.arrowDown);
    }
    await home.press(LogicalKeyboardKey.select);
    expect(home.channel.uninstallRequests, ['a1']);
  });
}
