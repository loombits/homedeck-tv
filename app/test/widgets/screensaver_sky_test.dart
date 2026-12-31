import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/home_theme.dart';
import 'package:homedeck/domain/sky_scene.dart';
import 'package:homedeck/domain/weather_reading.dart';
import 'package:homedeck/features/home/christmas/christmas_assets.dart';
import 'package:homedeck/features/home/christmas/christmas_sky.dart';
import 'package:homedeck/features/home/christmas/christmas_specs.dart';
import 'package:homedeck/features/home/sky/sky_painter.dart';
import 'package:homedeck/features/home/sky/sky_specs.dart';
import 'package:homedeck/features/home/sky/weather_sky.dart';
import 'package:homedeck/features/screensaver/screensaver_sky.dart';

import '../helpers/fakes.dart';

const pune = GeoPlace(name: 'Pune', lat: 18.52, lon: 73.86);

WeatherReading reading({double lat = 18.52, TempUnits units = TempUnits.c}) => WeatherReading(
  temperature: 24,
  units: units,
  weatherCode: 61,
  isDay: true,
  fetchedAt: DateTime.now(),
  lat: lat,
  lon: 73.86,
);

Future<void> pumpSky(
  WidgetTester tester, {
  MotionMode motion = MotionMode.full,
  bool disableAnimations = false,
  ThemeChoice theme = ThemeChoice.original,
}) async {
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (disableAnimations) {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      child: ScreensaverSky(reading: reading(), motion: motion, theme: theme),
    ),
  );
}

ui.Image _tiny(double w, double h) => ChristmasSprites.record(w, h, (_) {});

/// Small stand-in Christmas pictures, so no image decoding is needed.
void fakeChristmasPictures() {
  ChristmasSprites.reset();
  ChristmasSprites.loader = () async => ChristmasSprites(
    birds: _tiny(360, 2160),
    deer: {for (final d in ChristmasLook.deer) d.name: (_tiny(64, 64), _tiny(64, 64))},
    santa: _tiny(356, 171),
    dot: _tiny(64, 64),
    glint: _tiny(64, 64),
    puff: _tiny(64, 64),
    aurora: _tiny(64, 64),
    rays: _tiny(64, 64),
  );
  ChristmasAssets.pictureLoader = (name) async =>
      name.startsWith('frame') ? _tiny(1920, ChristmasAssets.frameHeight) : _tiny(1920, 1080);
  addTearDown(ChristmasSprites.reset);
}

SkyViewState skyState(WidgetTester tester) => tester.state<SkyViewState>(find.byType(SkyView));

Iterable<CustomPainter?> painters(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.descendant(of: find.byType(SkyView), matching: find.byType(CustomPaint)))
    .map((p) => p.painter);

/// Unmounts the sky so its clock and bake timers stop before the test ends.
Future<void> unmount(WidgetTester tester) => tester.pumpWidget(const SizedBox.shrink());

void main() {
  testWidgets('full screen sky at the full tier, without the home shade, and it moves', (tester) async {
    await pumpSky(tester);
    final view = tester.widget<SkyView>(find.byType(SkyView));
    expect(view.tier, SkyTier.full);
    expect(view.shade, isFalse);
    expect(view.scene.kind, WeatherKind.rain);
    expect(tester.getSize(find.byType(SkyView)), const Size(1920, 1080));
    // Grown from the top so the land (ending at y 900) reaches the bottom edge: no black band.
    final grown = tester.getRect(find.byType(SkyView));
    expect(grown.top, 0);
    expect(grown.height * SkyGeometry.nearBottom / SkyGeometry.height, closeTo(1080, .01));
    expect(painters(tester).whereType<SkyShadePainter>(), isEmpty);
    expect(painters(tester).whereType<SkyPainter>(), hasLength(1));

    await bakeSky(tester);
    expect(skyState(tester).assets, isNotNull);
    expect(skyState(tester).animating, isTrue);
    await unmount(tester);
  });

  testWidgets('bakes and moves with no launcher channel (the screensaver engine has no plugins)', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('homedeck/launcher'), (call) {
      calls.add(call);
      throw MissingPluginException();
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('homedeck/launcher'),
        null,
      ),
    );
    await pumpSky(tester);
    await bakeSky(tester);
    expect(skyState(tester).assets!.tier, SkyTier.full);
    expect(skyState(tester).animating, isTrue);
    expect(calls, isEmpty);
    await unmount(tester);
  });

  testWidgets('a still frame with Motion effects Reduced or animations off', (tester) async {
    await pumpSky(tester, motion: MotionMode.reduced);
    await bakeSky(tester);
    expect(skyState(tester).assets, isNotNull);
    expect(skyState(tester).animating, isFalse);
    await unmount(tester);

    await pumpSky(tester, disableAnimations: true);
    await bakeSky(tester);
    expect(skyState(tester).assets, isNotNull);
    expect(skyState(tester).animating, isFalse);
    await unmount(tester);
  });

  testWidgets('the home screen keeps its shade', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SkyView(
          scene: SkyScene(kind: WeatherKind.clear, time: SkyTime.day),
          animate: false,
        ),
      ),
    );
    expect(painters(tester).whereType<SkyShadePainter>(), hasLength(1));
    await unmount(tester);
  });

  testWidgets('follows Settings → Theme: Christmas fills the screen without the 1.2x zoom', (tester) async {
    fakeChristmasPictures();
    await pumpSky(tester, theme: ThemeChoice.christmas);
    expect(find.byType(SkyView), findsNothing);
    final view = tester.widget<ChristmasView>(find.byType(ChristmasView));
    expect(view.fullScreen, isTrue);
    expect(view.shade, isFalse);
    expect(view.tier, SkyTier.full);
    expect(view.scene.kind, WeatherKind.rain);
    expect(tester.getRect(find.byType(ChristmasView)), const Rect.fromLTWH(0, 0, 1920, 1080));
    expect(find.byType(Transform), findsNothing);
    await bakeSky(tester);
    expect(tester.state<ChristmasViewState>(find.byType(ChristmasView)).assets, isNotNull);
    await unmount(tester);
  });

  testWidgets('Auto is Christmas in December and January and the original sky otherwise', (tester) async {
    expect(HomeTheme.of(ThemeChoice.auto, DateTime(2026, 12, 20)), HomeTheme.christmas);
    expect(HomeTheme.of(ThemeChoice.auto, DateTime(2027, 2, 2)), HomeTheme.original);
    fakeChristmasPictures();
    await pumpSky(tester, theme: ThemeChoice.auto);
    final christmas = HomeTheme.of(ThemeChoice.auto, DateTime.now()) == HomeTheme.christmas;
    expect(find.byType(ChristmasView), christmas ? findsOneWidget : findsNothing);
    expect(find.byType(SkyView), christmas ? findsNothing : findsOneWidget);
    await unmount(tester);
  });

  group('loadScreensaverData', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('homedeck_screensaver'));
    tearDown(() => dir.deleteSync(recursive: true));

    void write(String name, Object json) => File('${dir.path}/$name').writeAsStringSync(jsonEncode(json));

    test('the theme choice reaches the screensaver', () async {
      write('settings.json', const AppSettings(theme: ThemeChoice.christmas).toJson());
      expect((await loadScreensaverData(dir)).$1.theme, ThemeChoice.christmas);
    });

    test('the saved reading for the current city and units', () async {
      final settings = const AppSettings().withCity(pune).copyWith(motion: MotionMode.reduced);
      write('settings.json', settings.toJson());
      write('weather_cache.json', reading().toJson());
      final (loaded, weather) = await loadScreensaverData(dir);
      expect(loaded.motion, MotionMode.reduced);
      expect(weather?.weatherCode, 61);
    });

    test('no reading for another city, other units, or weather off', () async {
      write('settings.json', const AppSettings().withCity(pune).toJson());
      write('weather_cache.json', reading(lat: 40).toJson());
      expect((await loadScreensaverData(dir)).$2, isNull);
      write('weather_cache.json', reading(units: TempUnits.f).toJson());
      expect((await loadScreensaverData(dir)).$2, isNull);
      write('settings.json', const AppSettings().withCity(pune).copyWith(weatherOn: false).toJson());
      write('weather_cache.json', reading().toJson());
      expect((await loadScreensaverData(dir)).$2, isNull);
    });

    test('missing or broken files give the defaults; a half-written settings file is left alone', () async {
      expect(await loadScreensaverData(dir), (const AppSettings(), null));
      File('${dir.path}/settings.json').writeAsStringSync('{broken');
      File('${dir.path}/settings.json.tmp').writeAsStringSync('{}');
      expect(await loadScreensaverData(dir), (const AppSettings(), null));
      expect(File('${dir.path}/settings.json.tmp').existsSync(), isTrue);
    });
  });
}
