import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/features/home/app_tile.dart';
import 'package:homedeck/features/settings/settings_screen.dart';
import 'package:homedeck/platform/package_events.dart';

import '../helpers/fakes.dart';

void main() {
  final dock = ['a1', 'a2', 'a3'];
  final grid = ['g1', 'g2', 'g3', 'g4', 'g5', 'g6', 'g7'];
  HomeHarness harness(WidgetTester tester, {List<String>? dockApps}) => HomeHarness(
    tester,
    apps: [
      for (final p in [...dock, ...grid]) app(p),
    ],
    layout: LayoutState(dock: dockApps ?? dock, order: grid),
  );

  testWidgets('starts on the first dock tile; left/right stop at the ends; the gear is last', (tester) async {
    final home = harness(tester);
    await home.pump();
    expect(home.focused, 'a1');
    await home.press(LogicalKeyboardKey.arrowLeft);
    expect(home.focused, 'a1');
    for (var i = 0; i < 4; i++) {
      await home.press(LogicalKeyboardKey.arrowRight);
    }
    expect(home.focused, 'gear');
  });

  testWidgets('dock <-> grid keeps the column; Back closes the grid', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(home.focused, 'g2');
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(home.focused, 'g7');
    await home.press(LogicalKeyboardKey.arrowUp);
    await home.press(LogicalKeyboardKey.arrowUp);
    expect(home.focused, 'a2');

    await home.press(LogicalKeyboardKey.arrowDown);
    await home.press(LogicalKeyboardKey.arrowDown);
    await home.press(LogicalKeyboardKey.goBack);
    expect(home.focused, 'a2');
  });

  testWidgets('from the gear, Down goes to its column and Up comes back to the gear', (tester) async {
    final home = harness(tester);
    await home.pump();
    for (var i = 0; i < 3; i++) {
      await home.press(LogicalKeyboardKey.arrowRight);
    }
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(home.focused, 'g4');
    await home.press(LogicalKeyboardKey.arrowUp);
    expect(home.focused, 'gear');
  });

  testWidgets('Up from the dock highlights the clock; Down and Back return to the same tile', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowUp);
    expect(home.focused, 'clock');
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(home.focused, 'a2');
    await home.press(LogicalKeyboardKey.arrowUp);
    await home.press(LogicalKeyboardKey.goBack);
    expect(home.focused, 'a2');
  });

  testWidgets('OK on the clock and on the gear opens Settings; Back returns', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowUp);
    await home.press(LogicalKeyboardKey.select);
    expect(find.byType(SettingsScreen), findsOneWidget);
    // About is the last section in the list.
    for (var i = 0; i < 8; i++) {
      await home.press(LogicalKeyboardKey.arrowDown);
    }
    expect(find.textContaining('Version 1.0.0 (build 1)'), findsOneWidget);
    await home.press(LogicalKeyboardKey.goBack);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(home.focused, 'clock');
  });

  testWidgets('Home closes Settings and the grid and highlights the last dock tile', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowDown);
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(home.focused, 'g7');

    home.channel.pressHome();
    await home.settle();
    expect(home.focused, 'a3');

    for (var i = 0; i < 4; i++) {
      await home.press(LogicalKeyboardKey.arrowRight);
    }
    await home.press(LogicalKeyboardKey.select); // gear -> Settings
    expect(find.byType(SettingsScreen), findsOneWidget);
    home.channel.pressHome();
    await home.settle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(home.focused, 'gear');
  });

  testWidgets('OK opens the app; a failed launch shows a message', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.select);
    expect(home.channel.launched, ['a1']);

    home.channel.launchResult = false;
    await home.press(LogicalKeyboardKey.select);
    expect(find.text("Couldn't open a1"), findsOneWidget);
  });

  testWidgets('empty dock: starts on the first grid tile and shows the hint', (tester) async {
    final home = harness(tester, dockApps: []);
    await home.pump();
    expect(home.focused, 'g1');
    expect(find.text('Long-press an app and choose Add to favourites'), findsOneWidget);
  });

  testWidgets('focus stays on the same app across installs and uninstalls', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(home.focused, 'g2');

    home.channel.apps = [
      for (final p in [...dock, ...grid, 'new'])
        if (p != 'g1') app(p),
    ];
    home.events.controller.add(const PackageEvent(PackageEventKind.removed, 'g1'));
    await home.settle();
    expect(home.focused, 'g2');
    expect(home.store.saved.order, ['g2', 'g3', 'g4', 'g5', 'g6', 'g7', 'new']);

    home.channel.apps = home.channel.apps!.where((a) => a.packageName != 'g2').toList();
    home.events.controller.add(const PackageEvent(PackageEventKind.removed, 'g2'));
    await home.settle();
    expect(home.focused, 'g3');
  });

  testWidgets('dock and grid scroll so the highlighted tile stays inside the safe margins', (tester) async {
    final dockApps = [for (var i = 0; i < 8; i++) 'd$i'];
    final gridApps = [for (var i = 0; i < 40; i++) 'g$i'];
    final home = HomeHarness(
      tester,
      apps: [
        for (final p in [...dockApps, ...gridApps]) app(p),
      ],
      layout: LayoutState(dock: dockApps, order: gridApps),
    );
    await home.pump();
    for (var i = 0; i < 8; i++) {
      await home.press(LogicalKeyboardKey.arrowRight);
    }
    expect(home.focused, 'gear');
    expect(tester.getRect(find.byType(GearTile)).right, lessThanOrEqualTo(1920 - 96));

    for (var i = 0; i < 6; i++) {
      await home.press(LogicalKeyboardKey.arrowDown);
    }
    expect(home.focused, 'g29');
    final tile = tester.getRect(find.byKey(const ValueKey('g29')));
    expect(tile.bottom, lessThanOrEqualTo(1080 - 54));
    expect(tile.top, greaterThanOrEqualTo(54));
  });

  testWidgets('a held arrow key moves focus at once without the scale animation', (tester) async {
    final home = harness(tester);
    await home.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight, platform: 'android');
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight, platform: 'android');
    await tester.pump();
    expect(home.focused, 'a3');
    AppTile tile(String p) => tester.widget<AppTile>(find.byKey(ValueKey(p)));
    expect(tile('a3').instant, isTrue);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight, platform: 'android');
    await home.settle();
    expect(tile('a3').instant, isFalse);
  });

  testWidgets('app list failure shows a retry message; OK tries again', (tester) async {
    final home = HomeHarness(tester, apps: []);
    home.channel.apps = null;
    await home.pump();
    expect(find.text("Couldn't load your apps. Press OK to try again."), findsOneWidget);

    home.channel.apps = [app('a1')];
    await home.press(LogicalKeyboardKey.select);
    expect(find.text("Couldn't load your apps. Press OK to try again."), findsNothing);
    expect(home.focused, 'a1');
  });
}
