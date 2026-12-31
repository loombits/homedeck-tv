import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/device_type.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/domain/weather_reading.dart';
import 'package:homedeck/features/settings/city_search_screen.dart';
import 'package:homedeck/features/settings/settings_screen.dart';
import 'package:homedeck/platform/launcher_channel.dart';

import '../helpers/fakes.dart';

const up = LogicalKeyboardKey.arrowUp;
const down = LogicalKeyboardKey.arrowDown;
const left = LogicalKeyboardKey.arrowLeft;
const right = LogicalKeyboardKey.arrowRight;
const ok = LogicalKeyboardKey.select;
const back = LogicalKeyboardKey.goBack;

/// Home screen with Settings opened from the clock corner.
Future<HomeHarness> openSettings(
  WidgetTester tester, {
  DeviceType device = DeviceType.shield,
  AppSettings settings = const AppSettings(firstRunDone: true),
  LayoutState? layout,
  void Function(HomeHarness)? setUp,
}) async {
  final home = HomeHarness(
    tester,
    apps: [
      app('a1', label: 'Alpha'),
      app('h1', label: 'Hidden one'),
      app('h2', label: 'Another'),
    ],
    layout: layout ?? LayoutState(dock: ['a1']),
    settings: settings,
    device: device,
  );
  setUp?.call(home);
  await home.pump();
  await home.pressAll([up, ok]);
  expect(find.byType(SettingsScreen), findsOneWidget);
  return home;
}

/// Moves down the section list to [title] and enters its pane.
Future<void> enter(HomeHarness home, String title, List<String> sections) async {
  for (var i = 0; i < sections.indexOf(title); i++) {
    await home.press(down);
  }
  await home.press(right);
}

const shieldSections = [
  'Wallpaper',
  'Theme',
  'Weather',
  'Clock',
  'Motion effects',
  'Hidden apps',
  'Screensaver',
  'Home button',
  'About',
];

const fireTvSections = [
  'Wallpaper',
  'Theme',
  'Weather',
  'Clock',
  'Motion effects',
  'Hidden apps',
  'Home button',
  'Amazon home',
  'About',
];

void main() {
  testWidgets('Fire TV: no Screensaver section, Amazon home is there', (tester) async {
    final home = await openSettings(tester, device: DeviceType.fireTv);
    expect(find.text('Screensaver'), findsNothing);
    expect(find.text('Amazon home'), findsOneWidget);
    await enter(home, 'Amazon home', fireTvSections);
    expect(find.text('Open Amazon home'), findsOneWidget);
    await home.press(ok);
    expect(home.channel.amazonHomeOpened, 1);
  });

  testWidgets('Fire TV: no screensaver choice in any pane, and the screensaver is never touched', (tester) async {
    final home = await openSettings(tester, device: DeviceType.fireTv);
    // The highlighted section's pane shows next to the list, so stepping down the list visits every pane.
    for (final section in fireTvSections) {
      expect(find.text('Animation'), findsNothing, reason: section);
      expect(find.text('Solid background'), findsNothing, reason: section);
      expect(find.text('Device default'), findsNothing, reason: section);
      if (section == 'Amazon home') expect(find.text('Open Amazon home'), findsOneWidget);
      await home.press(down);
    }
    expect(home.channel.screensaverCalls, isEmpty);
  });

  testWidgets('Shield: Screensaver section is there, Amazon home is not', (tester) async {
    await openSettings(tester);
    expect(find.text('Screensaver'), findsOneWidget);
    expect(find.text('Amazon home'), findsNothing);
  });

  testWidgets('Wallpaper: pick a built-in, change the dim level; Back leaves the pane then Settings', (tester) async {
    final home = await openSettings(tester);
    await home.press(right); // into Wallpaper: the built-in strip
    await home.pressAll([right, ok]);
    expect(home.settings.wallpaper, const BuiltInWallpaper('gradient-2'));
    expect(home.settingsStore.saved.wallpaper, const BuiltInWallpaper('gradient-2'));

    await home.pressAll([down, down]); // Pick from TV storage, then Dim level
    await home.pressAll([right, right]);
    expect(home.settings.dim, 60);
    for (var i = 0; i < 5; i++) {
      await home.press(right);
    }
    expect(home.settings.dim, 80);
    expect(find.text('80%'), findsOneWidget);

    await home.press(back); // leaves the pane
    expect(find.byType(SettingsScreen), findsOneWidget);
    await home.press(back); // leaves Settings
    expect(find.byType(SettingsScreen), findsNothing);
  });

  testWidgets('Wallpaper: a picture from TV storage is copied and used', (tester) async {
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 9]);
    final home = await openSettings(
      tester,
      setUp: (h) {
        h.channel.images = [StorageImage(uri: 'content://media/1', name: 'beach.jpg', dateTaken: DateTime(2026))];
        h.channel.imageBytes['content://media/1'] = jpeg;
      },
    );
    await home.pressAll([right, down, ok]);
    expect(find.text('beach.jpg'), findsOneWidget);
    await home.press(ok);
    expect(home.settingsStore.wallpaper, jpeg);
    expect(home.settings.wallpaper, isA<FileWallpaper>());
  });

  testWidgets('Clock and Motion effects switches save at once', (tester) async {
    final home = await openSettings(tester);
    await enter(home, 'Clock', shieldSections);
    await home.press(ok);
    expect(home.settings.showDate, isFalse);
    await home.pressAll([back, down, right, ok]); // Motion effects: Full (Shield default) -> Reduced
    expect(home.settings.motion, MotionMode.reduced);
    expect(find.text('Reduced'), findsWidgets);
  });

  testWidgets('Theme: OK steps Auto, Original, Christmas and saves at once', (tester) async {
    final home = await openSettings(tester);
    await enter(home, 'Theme', shieldSections);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.textContaining('Christmas Wonderland in December and January'), findsOneWidget);
    await home.press(ok);
    expect(home.settings.theme, ThemeChoice.original);
    expect(find.text('Original'), findsOneWidget);
    await home.press(ok);
    expect(home.settings.theme, ThemeChoice.christmas);
    await home.press(ok);
    expect(home.settings.theme, ThemeChoice.auto);
    await tester.pump(const Duration(seconds: 2));
    expect(home.settingsStore.saved.theme, ThemeChoice.auto);
  });

  testWidgets('Hidden apps: OK unhides and says so', (tester) async {
    final home = await openSettings(
      tester,
      layout: LayoutState(dock: ['a1'], hidden: ['h1', 'h2']),
    );
    await enter(home, 'Hidden apps', shieldSections);
    expect(find.text('Another'), findsOneWidget); // sorted by name: Another, Hidden one
    await home.press(ok);
    expect(find.text('Another is back on the home screen.'), findsOneWidget);
    expect(home.store.saved.hidden, ['h1']);
    expect(home.store.saved.order.last, 'h2');
    await home.press(ok);
    expect(find.textContaining('No hidden apps'), findsOneWidget);
  });

  testWidgets(
    'Screensaver: Animation remembers the previous one; Solid only changes the look; Device default puts it back',
    (tester) async {
      final home = await openSettings(
        tester,
        setUp: (h) {
          h.channel.screensaver = const ScreensaverStatus(canSwitch: true);
          h.channel.onSetScreensaver = (enabled, previous) =>
              ScreensaverSwitch(ScreensaverSwitchMode.switched, previous: enabled ? 'com.google/.Backdrop' : null);
        },
      );
      await enter(home, 'Screensaver', shieldSections);
      expect(find.text('Device default'), findsOneWidget);
      await home.press(ok);
      expect(home.settings.screensaverEnabled, isTrue);
      expect(home.settings.screensaverBackground, ScreensaverBackground.sky);
      expect(home.settings.previousScreensaverComponent, 'com.google/.Backdrop');
      expect(find.text('HomeDeck screensaver is on.'), findsOneWidget);
      expect(find.text('Animation'), findsOneWidget);

      await home.press(ok);
      expect(home.channel.screensaverCalls, hasLength(1));
      expect(home.settings.screensaverBackground, ScreensaverBackground.solid);
      expect(find.text('Solid background'), findsOneWidget);

      await home.press(ok);
      expect(home.channel.screensaverCalls.last, (false, 'com.google/.Backdrop'));
      expect(find.text('Device default'), findsOneWidget);
      expect(home.settings.screensaverEnabled, isFalse);
      expect(home.settings.previousScreensaverComponent, isNull);
    },
  );

  testWidgets('Screensaver: an old 1.2.0 Black choice shows as Solid background, in use', (tester) async {
    final home = await openSettings(
      tester,
      settings: AppSettings.fromJson({
        'schema': 1,
        'firstRunDone': true,
        'screensaverEnabled': true,
        'screensaverBackground': 'black',
      })!,
      setUp: (h) => h.channel.screensaver = const ScreensaverStatus(componentEnabled: true, isActive: true),
    );
    await enter(home, 'Screensaver', shieldSections);
    expect(find.text('Solid background'), findsOneWidget);
    expect(find.text("In use as the TV's screensaver"), findsOneWidget);
    expect(find.text('Black'), findsNothing);
  });

  testWidgets('Screensaver: an old 1.2.0 Wallpaper choice shows as Animation', (tester) async {
    final home = await openSettings(
      tester,
      settings: AppSettings.fromJson({
        'schema': 1,
        'firstRunDone': true,
        'screensaverEnabled': true,
        'screensaverBackground': 'wallpaper',
      })!,
      setUp: (h) => h.channel.screensaver = const ScreensaverStatus(componentEnabled: true, isActive: true),
    );
    await enter(home, 'Screensaver', shieldSections);
    expect(find.text('Animation'), findsOneWidget);
    expect(find.text('Solid background'), findsNothing);
  });

  testWidgets('Screensaver without the permission: a note first, then the TV settings', (tester) async {
    final home = await openSettings(
      tester,
      setUp: (h) =>
          h.channel.onSetScreensaver = (_, _) => const ScreensaverSwitch(ScreensaverSwitchMode.openedSettings),
    );
    await enter(home, 'Screensaver', shieldSections);
    await home.press(ok);
    expect(find.text('Choose HomeDeck Clock in the list, then press Back.'), findsOneWidget);
    expect(home.channel.screensaverCalls, isEmpty);
    await home.press(ok);
    expect(home.channel.screensaverCalls.single.$1, isTrue);
    expect(home.settings.screensaverEnabled, isTrue);
  });

  testWidgets('Screensaver without the permission on a TV with no screensaver list: stays off and says why', (
    tester,
  ) async {
    final home = await openSettings(
      tester,
      setUp: (h) =>
          h.channel.onSetScreensaver = (_, _) => const ScreensaverSwitch(ScreensaverSwitchMode.noSettingsPage),
    );
    await enter(home, 'Screensaver', shieldSections);
    await home.pressAll([ok, ok]); // the note, then its OK
    expect(home.channel.screensaverCalls.single.$1, isTrue);
    expect(home.settings.screensaverEnabled, isFalse);
    expect(find.textContaining("Couldn't open this TV's screensaver list"), findsOneWidget);
  });

  test('Screensaver switch result: noSettingsPage is read from the channel', () {
    expect(ScreensaverSwitch.fromMap({'mode': 'noSettingsPage'}).mode, ScreensaverSwitchMode.noSettingsPage);
  });

  testWidgets('Screensaver off without the permission while ours is active: asks to pick another', (tester) async {
    final home = await openSettings(
      tester,
      // Solid background: the next choice is Device default.
      settings: const AppSettings(
        firstRunDone: true,
        screensaverEnabled: true,
        screensaverBackground: ScreensaverBackground.solid,
      ),
      setUp: (h) {
        h.channel.screensaver = const ScreensaverStatus(componentEnabled: true, isActive: true);
        h.channel.onSetScreensaver = (_, _) => const ScreensaverSwitch(ScreensaverSwitchMode.openedSettings);
      },
    );
    await enter(home, 'Screensaver', shieldSections);
    await home.press(ok);
    expect(find.textContaining('Choose another one in the list'), findsOneWidget);
    expect(home.channel.screensaverCalls, isEmpty);
    await home.press(ok);
    expect(home.channel.screensaverCalls.single.$1, isFalse);
    expect(home.settings.screensaverEnabled, isFalse);
    expect(find.textContaining('previous screensaver is back'), findsNothing);
  });

  testWidgets('Home button on Fire TV: catcher switch greyed until set up', (tester) async {
    final home = await openSettings(tester, device: DeviceType.fireTv);
    await enter(home, 'Home button', fireTvSections);
    expect(find.text('Home catcher is not set up'), findsOneWidget);
    expect(find.text('Run setup-firetv.ps1 from a PC first'), findsOneWidget);
  });

  testWidgets('Weather: type a city with the key grid, pick a place; weather turns on', (tester) async {
    final home = await openSettings(
      tester,
      setUp: (h) {
        h.weather.places = [const GeoPlace(name: 'Pune, Maharashtra, India', lat: 18.52, lon: 73.86)];
        h.weather.onFetch = (lat, lon, units) => WeatherReading(
          temperature: 24.3,
          units: units,
          weatherCode: 0,
          isDay: true,
          fetchedAt: DateTime.now(),
          lat: lat,
          lon: lon,
        );
      },
    );
    await enter(home, 'Weather', shieldSections);
    await home.press(ok); // Show weather is disabled until a city is set, so City is highlighted first
    expect(find.byType(CitySearchScreen), findsOneWidget);

    // P is row 2, column 6.
    await home.pressAll([down, right, right, right, right, right, ok]);
    expect(find.text('P|'), findsOneWidget);
    await home.pressAll([down, down, right, ok]); // Space / Delete / Search row: Search
    expect(home.weather.searches, ['P']);
    expect(find.text('Pune, Maharashtra, India'), findsOneWidget);
    await home.press(ok);

    expect(find.byType(CitySearchScreen), findsNothing);
    expect(home.settings.weatherCity, 'Pune, Maharashtra, India');
    expect(home.settings.showWeather, isTrue);
    expect(home.weather.fetches, 1);

    await home.pressAll([back, back]);
    expect(find.text('24°C'), findsOneWidget);
  });

  testWidgets('City search without internet shows the message', (tester) async {
    final home = await openSettings(tester, setUp: (h) => h.weather.searchFails = true);
    await enter(home, 'Weather', shieldSections);
    await home.pressAll([ok, ok, down, down, down, right, right, ok]);
    expect(find.text("Can't search right now. Check the TV's internet connection."), findsOneWidget);
    await home.press(left);
    await home.press(back);
    expect(find.byType(CitySearchScreen), findsNothing);
  });
}
