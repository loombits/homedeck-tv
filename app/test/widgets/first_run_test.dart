import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/device_type.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/features/first_run/first_run_flow.dart';
import 'package:homedeck/features/home/home_screen.dart';
import 'package:homedeck/features/settings/city_search_screen.dart';

import '../helpers/fakes.dart';

const ok = LogicalKeyboardKey.select;
const right = LogicalKeyboardKey.arrowRight;
const down = LogicalKeyboardKey.arrowDown;
const back = LogicalKeyboardKey.goBack;

HomeHarness firstRun(WidgetTester tester, {DeviceType device = DeviceType.fireTv}) => HomeHarness(
  tester,
  apps: [app('a1')],
  layout: LayoutState(dock: ['a1']),
  settings: const AppSettings(),
  device: device,
);

void main() {
  testWidgets('shows the five pages once; skipping set-up and weather opens the home screen', (tester) async {
    final home = firstRun(tester);
    await home.pumpApp();
    expect(find.byType(FirstRunFlow), findsOneWidget);
    expect(find.text('Welcome to HomeDeck'), findsOneWidget);

    await home.press(ok);
    expect(find.text('This looks like a Fire TV.'), findsOneWidget);
    await home.press(ok);
    expect(find.text('Home button'), findsOneWidget);
    expect(find.text('Home catcher is not set up'), findsOneWidget);
    expect(find.text('This needs a PC. You can do this later from Settings → Home button.'), findsOneWidget);
    await home.pressAll([right, ok]); // Skip
    expect(find.text('Show the weather? Type your city.'), findsOneWidget);
    await home.pressAll([right, ok]); // Skip: no weather for now
    expect(find.text('All set'), findsOneWidget);
    expect(home.settings.firstRunDone, isFalse);

    await home.press(ok);
    expect(find.byType(FirstRunFlow), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(home.settings.firstRunDone, isTrue);
    expect(home.settingsStore.saved.firstRunDone, isTrue);
    expect(home.settings.showWeather, isFalse);
  });

  testWidgets('Back on the first page leaves the steps for good', (tester) async {
    final home = firstRun(tester, device: DeviceType.shield);
    await home.pumpApp();
    await home.press(back);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(home.settingsStore.saved.firstRunDone, isTrue);
  });

  testWidgets('Back on a later page goes to the previous one; an NVIDIA Shield is recognised', (tester) async {
    final home = firstRun(tester, device: DeviceType.shield);
    await home.pumpApp();
    await home.press(ok);
    expect(find.text('This looks like an NVIDIA Shield.'), findsOneWidget);
    await home.press(back);
    expect(find.text('Welcome to HomeDeck'), findsOneWidget);
  });

  testWidgets('picking a city on the weather page turns weather on and moves on', (tester) async {
    final home = firstRun(tester);
    home.weather.places = [const GeoPlace(name: 'Pune, Maharashtra, India', lat: 18.52, lon: 73.86)];
    await home.pumpApp();
    await home.pressAll([ok, ok, ok]); // Welcome, Your TV, Home button (Next)
    await home.press(ok); // Type your city
    expect(find.byType(CitySearchScreen), findsOneWidget);
    await home.pressAll([down, right, right, right, right, right, ok]); // P
    await home.pressAll([down, down, right, ok]); // Search
    await home.press(ok); // the first place
    expect(find.text('All set'), findsOneWidget);
    expect(home.settings.weatherCity, 'Pune, Maharashtra, India');
    expect(home.settings.weatherOn, isTrue);
  });
}
