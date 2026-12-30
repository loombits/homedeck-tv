import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/features/home/tv_settings_button.dart';
import 'package:homedeck/features/settings/settings_screen.dart';

import '../helpers/fakes.dart';

void main() {
  final dock = ['a1', 'a2', 'a3'];
  final grid = ['g1', 'g2', 'g3', 'g4', 'g5', 'g6', 'g7'];

  HomeHarness harness(WidgetTester tester, {List<String>? dockApps}) => HomeHarness(
    tester,
    apps: [for (final p in [...dock, ...grid]) app(p)],
    layout: LayoutState(dock: dockApps ?? dock, order: grid),
  );

  testWidgets('TvSettingsButton is shown on the home screen', (tester) async {
    final home = harness(tester);
    await home.pump();
    expect(find.byType(TvSettingsButton), findsOneWidget);
  });

  testWidgets('Up then Left highlights the TV settings button', (tester) async {
    final home = harness(tester);
    await home.pump();
    // From dock, Up goes to clock
    await home.press(LogicalKeyboardKey.arrowUp);
    expect(home.focused, 'clock');
    // From clock, Left goes to TV settings
    await home.press(LogicalKeyboardKey.arrowLeft);
    expect(tester.widget<TvSettingsButton>(find.byType(TvSettingsButton)).focused, isTrue);
    expect(home.focused, isNot('clock'));
  });

  testWidgets('OK on TV settings calls openSystemSettings once and does not open SettingsScreen',
      (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowUp);
    await home.press(LogicalKeyboardKey.arrowLeft);
    expect(home.channel.systemSettingsOpened, 0);
    await home.press(LogicalKeyboardKey.select);
    expect(home.channel.systemSettingsOpened, 1);
    expect(find.byType(SettingsScreen), findsNothing);
  });

  testWidgets('a false answer shows Not available on this TV', (tester) async {
    final home = harness(tester);
    home.channel.systemSettingsResult = false;
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowUp);
    await home.press(LogicalKeyboardKey.arrowLeft);
    await home.press(LogicalKeyboardKey.select);
    expect(find.text('Not available on this TV'), findsOneWidget);
  });

  testWidgets('Right from TV settings returns to the clock', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowUp);
    await home.press(LogicalKeyboardKey.arrowLeft);
    await home.press(LogicalKeyboardKey.arrowRight);
    expect(home.focused, 'clock');
  });

  testWidgets('Down from TV settings returns to the dock tile', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowUp);
    await home.press(LogicalKeyboardKey.arrowLeft);
    expect(find.byType(TvSettingsButton).evaluate().isNotEmpty, isTrue);
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(home.focused, 'a2');
  });

  testWidgets('Back from TV settings returns to the dock tile', (tester) async {
    final home = harness(tester);
    await home.pump();
    await home.press(LogicalKeyboardKey.arrowRight);
    await home.press(LogicalKeyboardKey.arrowUp);
    await home.press(LogicalKeyboardKey.arrowLeft);
    await home.press(LogicalKeyboardKey.goBack);
    expect(home.focused, 'a2');
  });
}
