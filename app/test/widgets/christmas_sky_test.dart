import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/data/settings_providers.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/device_type.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/domain/sky_scene.dart';
import 'package:homedeck/domain/weather_reading.dart';
import 'package:homedeck/features/home/christmas/christmas_assets.dart';
import 'package:homedeck/features/home/christmas/christmas_painter.dart';
import 'package:homedeck/features/home/christmas/christmas_sky.dart';
import 'package:homedeck/features/home/christmas/christmas_specs.dart';
import 'package:homedeck/features/home/sky/weather_sky.dart';

import '../helpers/fakes.dart';

ui.Image tiny([double w = 8, double h = 8]) => ChristmasSprites.record(w, h, (_) {});

/// Small stand-in pictures, so the tests need no image decoding.
void fakePictures() {
  ChristmasSprites.reset();
  ChristmasSprites.loader = () async => ChristmasSprites(
    birds: tiny(360, 2160),
    deer: {for (final d in ChristmasLook.deer) d.name: (tiny(64, 64), tiny(64, 64))},
    santa: tiny(356, 171),
    dot: tiny(64, 64),
    glint: tiny(64, 64),
    puff: tiny(64, 64),
    aurora: tiny(64, 64),
    rays: tiny(64, 64),
  );
  ChristmasAssets.pictureLoader = (name) async =>
      name.startsWith('frame') ? tiny(1920, ChristmasAssets.frameHeight) : tiny(1920, 1080);
  addTearDown(ChristmasSprites.reset);
}

HomeHarness harness(WidgetTester tester, {ThemeChoice theme = ThemeChoice.christmas, MotionMode? motion}) =>
    HomeHarness(
      tester,
      apps: [
        app('a1', label: 'Alpha'),
        app('g1'),
      ],
      layout: LayoutState(dock: ['a1'], order: ['g1']),
      device: DeviceType.shield,
      settings: AppSettings(firstRunDone: true, theme: theme, motion: motion),
    );

ChristmasViewState xmas(WidgetTester tester) =>
    tester.state<ChristmasViewState>(find.byType(ChristmasView, skipOffstage: false));

Future<void> loadChristmas(WidgetTester tester) async {
  await tester.pump(SkyView.bakeDelay);
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('Theme Christmas: Home shows Christmas Wonderland, which loads and moves', (tester) async {
    fakePictures();
    final home = harness(tester);
    await home.pump();
    expect(find.byType(ChristmasView), findsOneWidget);
    expect(find.byType(SkyView), findsNothing);
    await loadChristmas(tester);
    expect(xmas(tester).assets, isNotNull);
    expect(xmas(tester).animating, isTrue);
    // Clear sky with no weather: no clouds.
    expect(xmas(tester).assets!.scene.kind, WeatherKind.clear);
    expect(xmas(tester).assets!.cloudCount, 0);
  });

  testWidgets('Theme Original: Home keeps the original weather sky', (tester) async {
    fakePictures();
    final home = harness(tester, theme: ThemeChoice.original);
    await home.pump();
    expect(find.byType(SkyView), findsOneWidget);
    expect(find.byType(ChristmasView), findsNothing);
  });

  testWidgets('switching the theme in Settings changes the home sky at once', (tester) async {
    fakePictures();
    final home = harness(tester, theme: ThemeChoice.original);
    await home.pump();
    home.container.read(settingsProvider.notifier).update((s) => s.copyWith(theme: ThemeChoice.christmas));
    await tester.pump();
    expect(find.byType(ChristmasView), findsOneWidget);
  });

  testWidgets('Reduced motion: a still frame, nothing scheduled', (tester) async {
    fakePictures();
    final home = harness(tester, motion: MotionMode.reduced);
    await home.pump();
    await loadChristmas(tester);
    expect(xmas(tester).assets, isNotNull);
    expect(xmas(tester).animating, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('the grid open holds it still; background frees the pictures and loads them on return', (tester) async {
    fakePictures();
    final home = harness(tester);
    await home.pump();
    await loadChristmas(tester);
    await home.press(LogicalKeyboardKey.arrowDown);
    expect(xmas(tester).animating, isFalse);
    await home.press(LogicalKeyboardKey.arrowUp);
    expect(xmas(tester).animating, isTrue);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(xmas(tester).assets, isNull);
    expect(xmas(tester).animating, isFalse);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await loadChristmas(tester);
    expect(xmas(tester).assets, isNotNull);
    expect(xmas(tester).animating, isTrue);
  });

  testWidgets('a picture that fails to load leaves the plain sky, without an error on screen', (tester) async {
    fakePictures();
    ChristmasAssets.pictureLoader = (_) async => throw Exception('missing');
    final home = harness(tester);
    await home.pump();
    await loadChristmas(tester);
    expect(xmas(tester).assets, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every scene draws without errors at several moments', (tester) async {
    fakePictures();
    final sprites = await ChristmasSprites.load();
    for (final time in SkyTime.values) {
      for (final kind in WeatherKind.values) {
        for (final tier in SkyTier.values) {
          for (final withFrame in [false, true]) {
            final assets = ChristmasAssets.build(
              SkyScene(kind: kind, time: time),
              tier,
              tiny(1920, 1080),
              frame: withFrame ? tiny(1920, ChristmasAssets.frameHeight) : null,
            );
            for (final t in [0.0, 6.0, 13.3, 61.7]) {
              for (final fullScreen in [false, true]) {
                final recorder = ui.PictureRecorder();
                ChristmasPainter.paintScene(
                  ui.Canvas(recorder),
                  const ui.Size(1920, 1080),
                  assets,
                  sprites,
                  t,
                  fullScreen: fullScreen,
                );
                recorder.endRecording().dispose();
              }
            }
            assets.dispose();
          }
        }
      }
    }
  });

  testWidgets('the holly and lantern frame loads with the picture and is drawn over the clouds', (tester) async {
    fakePictures();
    final home = harness(tester);
    await home.pump();
    await loadChristmas(tester);
    final frame = xmas(tester).assets!.frame;
    expect(frame, isNotNull);
    expect(frame!.height, ChristmasAssets.frameHeight);
  });

  testWidgets('without the frame picture the scene still loads (clouds pass in front, as in 1.5.0)', (tester) async {
    fakePictures();
    ChristmasAssets.pictureLoader = (name) async =>
        name.startsWith('frame') ? throw Exception('missing') : tiny(1920, 1080);
    final home = harness(tester);
    await home.pump();
    await loadChristmas(tester);
    expect(xmas(tester).assets, isNotNull);
    expect(xmas(tester).assets!.frame, isNull);
  });

  testWidgets('Home keeps the plain band below the hills; the screensaver fills the screen', (tester) async {
    fakePictures();
    final sprites = await ChristmasSprites.load();
    Future<ui.Color?> bottomPixel({required bool fullScreen}) async {
      final white = ChristmasSprites.record(
        1920,
        1080,
        (c) => c.drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src),
      );
      final assets = ChristmasAssets.build(
        const SkyScene(kind: WeatherKind.clear, time: SkyTime.day),
        SkyTier.full,
        white,
      );
      final image = ChristmasSprites.record(1920, 1080, (c) {
        ChristmasPainter.paintScene(c, const ui.Size(1920, 1080), assets, sprites, 0, fullScreen: fullScreen);
      });
      final bytes = (await image.toByteData())!;
      final o = (1040 * 1920 + 40) * 4;
      image.dispose();
      assets.dispose();
      return ui.Color.fromARGB(bytes.getUint8(o + 3), bytes.getUint8(o), bytes.getUint8(o + 1), bytes.getUint8(o + 2));
    }

    await tester.runAsync(() async {
      expect(await bottomPixel(fullScreen: false), const ui.Color(0xFF0B0D10));
      final full = (await bottomPixel(fullScreen: true))!;
      expect(full.r, greaterThan(.9));
    });
  });
}
