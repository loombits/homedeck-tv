import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/device_type.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/domain/weather_reading.dart';
import 'package:homedeck/features/home/app_tile.dart';
import 'package:homedeck/features/home/clock_weather_corner.dart';
import 'package:homedeck/features/home/glide_frame.dart';
import 'package:homedeck/features/home/home_content.dart';
import 'package:homedeck/features/home/sky/weather_sky.dart';

import '../helpers/fakes.dart';

const right = LogicalKeyboardKey.arrowRight;
const down = LogicalKeyboardKey.arrowDown;

HomeHarness harness(WidgetTester tester, {DeviceType device = DeviceType.shield, AppSettings? settings}) => HomeHarness(
  tester,
  apps: [
    for (final p in ['a1', 'a2', 'a3', 'g1', 'g2', 'g3']) app(p),
  ],
  layout: LayoutState(dock: ['a1', 'a2', 'a3'], order: ['g1', 'g2', 'g3']),
  device: device,
  // The original sky, whatever today's date (Auto would show Christmas Wonderland in December and January).
  settings: settings ?? const AppSettings(firstRunDone: true, theme: ThemeChoice.original),
);

/// The gliding frame's on-screen rectangle (after every translation).
Rect frameOnScreen(WidgetTester tester) =>
    tester.getRect(find.descendant(of: find.byType(GlideFrame), matching: find.byType(SizedBox)).first);

Rect expectedFrame(WidgetTester tester, String package) =>
    GlideFrame.frameRect(tester.getRect(find.byKey(ValueKey(package))));

void expectRect(Rect actual, Rect expected) {
  expect(actual.left, moreOrLessEquals(expected.left, epsilon: 0.5));
  expect(actual.top, moreOrLessEquals(expected.top, epsilon: 0.5));
  expect(actual.width, moreOrLessEquals(expected.width, epsilon: 0.5));
  expect(actual.height, moreOrLessEquals(expected.height, epsilon: 0.5));
}

bool skyMoving(WidgetTester tester) => tester.state<SkyViewState>(find.byType(SkyView)).animating;

/// The opacity of each [EntranceRise]'s own fade (its direct child), not of fades inside the tiles.
Iterable<double> entranceOpacities(WidgetTester tester) sync* {
  for (final rise in find.byType(EntranceRise).evaluate()) {
    late FadeTransition fade;
    rise.visitChildElements((child) => fade = child.widget as FadeTransition);
    yield fade.opacity.value;
  }
}

Future<void> leaveAndComeBack(WidgetTester tester) async {
  for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
  for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  group('Full motion (Shield default)', () {
    testWidgets('the glass frame sits on the highlighted tile and glides to the next one', (tester) async {
      final home = harness(tester);
      await home.pump();
      expect(home.focused, 'a1');
      expectRect(frameOnScreen(tester), expectedFrame(tester, 'a1'));
      // The tiles leave the outline to the frame.
      // The weather sky moves (it replaced the wallpaper's slow zoom on Home).
      await home.settleSky();
      expect(skyMoving(tester), isTrue);

      await tester.sendKeyEvent(right, platform: 'android');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final midway = frameOnScreen(tester);
      expect(midway.left, greaterThan(expectedFrame(tester, 'a1').left));
      expect(midway.left, lessThan(expectedFrame(tester, 'a2').left));
      expect(find.byType(TileSheen), findsOneWidget);

      await home.settle();
      expect(home.focused, 'a2');
      expectRect(frameOnScreen(tester), expectedFrame(tester, 'a2'));
    });

    testWidgets('focus and frame stay together into the grid and back', (tester) async {
      final home = harness(tester);
      await home.pump();
      await home.pressAll([right, down]);
      expect(home.focused, 'g2');
      expectRect(frameOnScreen(tester), expectedFrame(tester, 'g2'));
      await home.press(LogicalKeyboardKey.arrowUp);
      expect(home.focused, 'a2');
      expectRect(frameOnScreen(tester), expectedFrame(tester, 'a2'));
    });

    testWidgets('a held arrow key snaps the frame and plays no sheen', (tester) async {
      final home = harness(tester);
      await home.pump();
      await tester.sendKeyDownEvent(right, platform: 'android');
      await tester.sendKeyRepeatEvent(right, platform: 'android');
      await tester.pump();
      expect(home.focused, 'a3');
      expectRect(frameOnScreen(tester), expectedFrame(tester, 'a3'));
      expect(find.byType(TileSheen), findsNothing);
      await tester.sendKeyUpEvent(right, platform: 'android');
      await home.settle();
    });

    testWidgets('the clock highlight hides the frame', (tester) async {
      final home = harness(tester);
      await home.pump();
      await home.press(LogicalKeyboardKey.arrowUp);
      expect(home.focused, 'clock');
      expect(find.byType(GlideFrame), findsNothing);
    });

    testWidgets('coming back to the front plays the entrance', (tester) async {
      final home = harness(tester);
      await home.pump();
      expect(entranceOpacities(tester), everyElement(1.0));
      await leaveAndComeBack(tester);
      await tester.pump(const Duration(milliseconds: 30));
      expect(entranceOpacities(tester).any((o) => o < 1), isTrue);
      await home.settle();
      expect(entranceOpacities(tester), everyElement(1.0));
    });

    testWidgets('the clock cross-fades its minute', (tester) async {
      final home = harness(tester);
      await home.pump();
      final switcher = tester.widget<AnimatedSwitcher>(
        find.descendant(of: find.byType(ClockWeatherCorner), matching: find.byType(AnimatedSwitcher)),
      );
      expect(switcher.duration, ClockWeatherCorner.clockFade);
    });
  });

  group('Reduced motion (picked on the Fire TV)', () {
    testWidgets('no frame, sheen, moving sky or entrance; tiles draw their own outline', (tester) async {
      final home = harness(
        tester,
        device: DeviceType.fireTv,
        settings: const AppSettings(firstRunDone: true, motion: MotionMode.reduced, theme: ThemeChoice.original),
      );
      await home.pump();
      expect(find.byType(GlideFrame), findsNothing);
      await home.settleSky();
      expect(skyMoving(tester), isFalse);
      await tester.sendKeyEvent(right, platform: 'android');
      await tester.pump();
      expect(find.byType(TileSheen), findsNothing);
      await home.settle();
      expect(home.focused, 'a2');

      await leaveAndComeBack(tester);
      await tester.pump(const Duration(milliseconds: 30));
      expect(entranceOpacities(tester), everyElement(1.0));
      final switcher = tester.widget<AnimatedSwitcher>(
        find.descendant(of: find.byType(ClockWeatherCorner), matching: find.byType(AnimatedSwitcher)),
      );
      expect(switcher.duration, Duration.zero);
    });

    testWidgets('choosing Full in Settings on a Fire TV turns the effects on', (tester) async {
      final home = harness(
        tester,
        device: DeviceType.fireTv,
        settings: const AppSettings(firstRunDone: true, motion: MotionMode.full, theme: ThemeChoice.original),
      );
      await home.pump();
      expect(find.byType(GlideFrame), findsOneWidget);
      await home.settleSky();
      expect(skyMoving(tester), isTrue);
    });
  });

  group('home screen life cycle', () {
    testWidgets('pending layout and settings are written when HomeDeck leaves the front', (tester) async {
      final home = harness(tester);
      await home.pumpApp();
      expect(home.store.flushes, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(home.store.flushes, greaterThan(0));
      expect(home.settingsStore.flushes, greaterThan(0));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await home.settle();
    });

    const pune = GeoPlace(name: 'Pune', lat: 18.52, lon: 73.86);
    WeatherReading reading(double temp, DateTime when) => WeatherReading(
      temperature: temp,
      units: TempUnits.c,
      weatherCode: 61,
      isDay: true,
      fetchedAt: when,
      lat: pune.lat,
      lon: pune.lon,
    );

    testWidgets('the corner shows the weather fetched when the home screen appears', (tester) async {
      final home = harness(tester, settings: const AppSettings(firstRunDone: true).withCity(pune));
      home.weather.onFetch = (_, _, _) => reading(24.3, DateTime.now());
      await home.pump();
      expect(home.weather.fetches, 1);
      expect(find.text('24°C'), findsOneWidget);
      expect(find.byIcon(Icons.umbrella_outlined), findsOneWidget);
      expect(find.textContaining('updated'), findsNothing);
    });

    testWidgets('offline: the earlier reading stays with its "updated" time', (tester) async {
      final home = harness(tester, settings: const AppSettings(firstRunDone: true).withCity(pune));
      final earlier = DateTime.now().subtract(const Duration(hours: 2));
      home.weather.cache = reading(19.6, earlier);
      await home.pump();
      expect(home.weather.fetches, 1);
      expect(find.text('20°C'), findsOneWidget);
      expect(find.textContaining('updated'), findsOneWidget);
    });

    testWidgets('weather off: the spot stays empty', (tester) async {
      final home = harness(
        tester,
        settings: const AppSettings(firstRunDone: true).withCity(pune).copyWith(weatherOn: false, showDate: false),
      );
      home.weather.cache = reading(19, DateTime.now());
      await home.pump();
      expect(home.weather.fetches, 0);
      expect(find.textContaining('°C'), findsNothing);
    });
  });
}
