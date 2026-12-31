import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/data/apps_repository.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/device_type.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/domain/sky_scene.dart';
import 'package:homedeck/domain/weather_reading.dart';
import 'package:homedeck/features/home/app_tile.dart';
import 'package:homedeck/features/home/sky/sky_painter.dart';
import 'package:homedeck/features/home/sky/weather_sky.dart';
import 'package:homedeck/features/home/top_shelf.dart';

import '../domain/banner_shape_test.dart' show pngHeader;
import '../helpers/fakes.dart';

HomeHarness harness(WidgetTester tester, DeviceType device, {MotionMode? motion}) => HomeHarness(
  tester,
  apps: [
    app('a1', label: 'Alpha'),
    app('a2', label: 'Beta'),
    app('g1'),
  ],
  layout: LayoutState(dock: ['a1', 'a2'], order: ['g1']),
  device: device,
  // The original sky, whatever today's date (Auto would show Christmas Wonderland in December and January).
  settings: AppSettings(firstRunDone: true, motion: motion, theme: ThemeChoice.original),
);

// Home stays built (offstage) under Settings, so look offstage too.
SkyViewState sky(WidgetTester tester) => tester.state<SkyViewState>(find.byType(SkyView, skipOffstage: false));

SkyPainter skyPainter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.descendant(of: find.byType(SkyView), matching: find.byType(CustomPaint)))
    .map((p) => p.painter)
    .whereType<SkyPainter>()
    .single;

Future<void> lifecycle(WidgetTester tester, List<AppLifecycleState> states) async {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
}

const toBackground = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
const toFront = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];

/// A [SkyView] whose scene and tier can be changed from the test.
class _Switcher extends StatefulWidget {
  const _Switcher({required this.animate, this.tier = SkyTier.full});

  final bool animate;
  final SkyTier? tier;

  @override
  State<_Switcher> createState() => _SwitcherState();
}

class _SwitcherState extends State<_Switcher> {
  SkyScene scene = const SkyScene(kind: WeatherKind.clear, time: SkyTime.day);
  late SkyTier? tier = widget.tier;

  void change(SkyScene next) => setState(() => scene = next);

  void setTier(SkyTier? next) => setState(() => tier = next);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: SkyView(scene: scene, animate: widget.animate, tier: tier),
  );
}

Future<void> pumpSwitcher(WidgetTester tester, {required bool animate, SkyTier? tier = SkyTier.full}) async {
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_Switcher(animate: animate, tier: tier));
}

_SwitcherState _switcher(WidgetTester tester) => tester.state<_SwitcherState>(find.byType(_Switcher));

ui.FrameTiming slowFrame() => frame(20);

/// A frame whose raster took [rasterMs], [index] frames (of 60 Hz) after the first.
ui.FrameTiming frame(int rasterMs, [int index = 0]) {
  final start = index * 16667;
  return ui.FrameTiming(
    vsyncStart: start,
    buildStart: start,
    buildFinish: start + 1000,
    rasterStart: start + 1000,
    rasterFinish: start + 1000 + rasterMs * 1000,
    rasterFinishWallTime: start + 1000 + rasterMs * 1000,
  );
}

/// Feeds the warm-up frames the slow-frame check skips after a new scene, a return to the front or an
/// uncover, so the next frames are checked.
void warmUp(WidgetTester tester) => sky(tester).onTimings(List.filled(sky(tester).warmUpLeft, frame(1)));

/// A full window of slow frames, after the warm-up.
Future<void> slowWindow(WidgetTester tester, [int rasterMs = 50]) async {
  warmUp(tester);
  sky(tester).onTimings([for (var i = 0; i < SkyView.framesChecked; i++) frame(rasterMs, i)]);
  await tester.pump();
}

/// How many times the sky time moves on during one second of 60 Hz frames.
Future<int> stepsInOneSecond(WidgetTester tester) async {
  final seen = <double>{skyPainter(tester).time.value};
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(microseconds: 16667));
    seen.add(skyPainter(tester).time.value);
  }
  return seen.length - 1;
}

void main() {
  group('motion', () {
    testWidgets('Reduced (picked on the Fire TV): one still frame, nothing scheduled, light tier', (tester) async {
      final home = harness(tester, DeviceType.fireTv, motion: MotionMode.reduced);
      await home.pump();
      await home.settleSky();
      expect(sky(tester).assets!.tier, SkyTier.light);
      expect(sky(tester).animating, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('Full (Shield): moves at 30 fps; stops under Settings, with the grid open and in the background', (
      tester,
    ) async {
      final home = harness(tester, DeviceType.shield);
      await home.pump();
      // Nothing baked during the entrance: the plain sky shows first.
      expect(sky(tester).assets, isNull);
      await home.settleSky();
      expect(sky(tester).animating, isTrue);
      expect(sky(tester).assets!.tier, SkyTier.full);
      final before = skyPainter(tester).time.value;
      await tester.pump(const Duration(seconds: 1));
      expect(skyPainter(tester).time.value - before, closeTo(1, .05));

      // Settings on top (clock corner, then OK).
      await home.press(LogicalKeyboardKey.arrowUp);
      await home.press(LogicalKeyboardKey.select);
      expect(sky(tester).animating, isFalse);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await home.settle();
      expect(sky(tester).animating, isTrue);

      // The grid open (clock -> dock -> grid): held still under its overlay.
      await home.press(LogicalKeyboardKey.arrowDown);
      await home.press(LogicalKeyboardKey.arrowDown);
      expect(home.focused, 'g1');
      expect(sky(tester).animating, isFalse);
      await home.press(LogicalKeyboardKey.arrowUp);
      expect(sky(tester).animating, isTrue);

      // Background: stopped and the images freed; rebaked on return.
      await lifecycle(tester, toBackground);
      expect(sky(tester).animating, isFalse);
      expect(sky(tester).assets, isNull);
      await lifecycle(tester, toFront);
      await home.settleSky();
      expect(sky(tester).assets, isNotNull);
      expect(sky(tester).animating, isTrue);
    });

    testWidgets('TV type unknown: nothing is baked, the plain sky shows', (tester) async {
      await pumpSwitcher(tester, animate: true, tier: null);
      await bakeSky(tester);
      expect(sky(tester).assets, isNull);
      expect(sky(tester).baking, isFalse);
      _switcher(tester).setTier(SkyTier.full);
      await tester.pump();
      await bakeSky(tester);
      expect(sky(tester).assets, isNotNull);
    });

    testWidgets('a new scene bakes after the delay, piece by piece, then cross-fades over 2 s', (tester) async {
      await pumpSwitcher(tester, animate: true);
      await bakeSky(tester);
      final first = sky(tester).assets!;
      _switcher(tester).change(const SkyScene(kind: WeatherKind.rain, time: SkyTime.day));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(sky(tester).baking, isTrue);
      expect(sky(tester).assets, same(first));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 16));
      // Still the old scene while the pieces bake.
      expect(sky(tester).assets, same(first));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(sky(tester).assets!.scene.kind, WeatherKind.rain);
      expect(skyPainter(tester).fadeFrom, isNotNull);
      await tester.pump(const Duration(milliseconds: 2100));
      await tester.pump();
      expect(skyPainter(tester).fadeFrom, isNull);
    });

    testWidgets('Reduced swaps scenes at once, with no fade', (tester) async {
      await pumpSwitcher(tester, animate: false);
      await bakeSky(tester);
      _switcher(tester).change(const SkyScene(kind: WeatherKind.snow, time: SkyTime.night));
      await tester.pump();
      await bakeSky(tester);
      expect(sky(tester).assets!.scene.kind, WeatherKind.snow);
      expect(skyPainter(tester).fadeFrom, isNull);
      expect(sky(tester).animating, isFalse);
    });

    testWidgets('slow frames step down: full -> light tier -> still frame', (tester) async {
      await pumpSwitcher(tester, animate: true);
      await bakeSky(tester);
      expect(sky(tester).animating, isTrue);
      await slowWindow(tester);
      await bakeSky(tester);
      expect(sky(tester).assets!.tier, SkyTier.light);
      expect(sky(tester).animating, isTrue);
      await slowWindow(tester);
      expect(sky(tester).animating, isFalse);
    });

    testWidgets('slow frames during the warm-up or a bake are not counted', (tester) async {
      await pumpSwitcher(tester, animate: true);
      await bakeSky(tester);
      expect(sky(tester).warmUpLeft, SkyView.warmUpFramesOf(SkyTier.full));
      // The warm-up swallows slow frames (e.g. waking from the screensaver).
      sky(tester).onTimings(List.filled(sky(tester).warmUpLeft, slowFrame()));
      sky(tester).onTimings([for (var i = 0; i < SkyView.framesChecked; i++) frame(8, i)]);
      await tester.pump();
      expect(sky(tester).assets!.tier, SkyTier.full);
      // A new scene baking piece by piece: its frames are not counted either.
      _switcher(tester).change(const SkyScene(kind: WeatherKind.rain, time: SkyTime.day));
      await tester.pump();
      await tester.pump(SkyView.bakeDelay);
      expect(sky(tester).baking, isTrue);
      sky(tester).onTimings(List.filled(SkyView.framesChecked, slowFrame()));
      await bakeSky(tester);
      expect(sky(tester).assets!.tier, SkyTier.full);
      expect(sky(tester).animating, isTrue);
    });

    testWidgets('a step down is cleared when Home comes back to the front', (tester) async {
      await pumpSwitcher(tester, animate: true);
      await bakeSky(tester);
      await slowWindow(tester);
      await bakeSky(tester);
      await slowWindow(tester);
      expect(sky(tester).animating, isFalse, reason: 'stepped down to a still frame');
      await lifecycle(tester, toBackground);
      await lifecycle(tester, toFront);
      await bakeSky(tester);
      expect(sky(tester).assets!.tier, SkyTier.full);
      expect(sky(tester).animating, isTrue);
      expect(sky(tester).warmUpLeft, SkyView.warmUpFramesOf(SkyTier.full));
    });

    testWidgets('a step down is cleared when Home is uncovered', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> show({required bool covered}) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TickerMode(
            enabled: !covered,
            child: const SkyView(
              scene: SkyScene(kind: WeatherKind.clear, time: SkyTime.day),
            ),
          ),
        ),
      );
      await show(covered: false);
      await bakeSky(tester);
      await slowWindow(tester);
      await bakeSky(tester);
      expect(sky(tester).assets!.tier, SkyTier.light);
      await show(covered: true);
      expect(sky(tester).animating, isFalse);
      await show(covered: false);
      await bakeSky(tester);
      expect(sky(tester).assets!.tier, SkyTier.full);
      expect(sky(tester).animating, isTrue);
    });

    testWidgets('frames are asked for only at the step rate (30 a second), not every vsync', (tester) async {
      await pumpSwitcher(tester, animate: true);
      await bakeSky(tester);
      await tester.pump();
      var asked = 0;
      for (var i = 0; i < 60; i++) {
        await tester.binding.delayed(const Duration(microseconds: 16667));
        if (tester.binding.hasScheduledFrame) {
          asked++;
          await tester.pump();
        }
      }
      expect(asked, inInclusiveRange(29, 31));
    });
  });

  group('light tier (Fire TV)', () {
    testWidgets('moves at 15 fps on a baked backdrop; the full tier at 30', (tester) async {
      await pumpSwitcher(tester, animate: true, tier: SkyTier.light);
      await bakeSky(tester);
      expect(sky(tester).assets!.tier, SkyTier.light);
      expect(sky(tester).assets!.backdrop, isNotNull);
      expect(sky(tester).animating, isTrue);
      expect(await stepsInOneSecond(tester), inInclusiveRange(14, 16));
      final before = skyPainter(tester).time.value;
      await tester.pump(const Duration(seconds: 1));
      expect(skyPainter(tester).time.value - before, closeTo(1, .1));

      _switcher(tester).setTier(SkyTier.full);
      await tester.pump();
      await bakeSky(tester);
      expect(sky(tester).assets!.tier, SkyTier.full);
      expect(await stepsInOneSecond(tester), inInclusiveRange(29, 31));
    });

    testWidgets('14 ms frames step the full tier down; the light one (15 fps) only past 40 ms', (tester) async {
      await pumpSwitcher(tester, animate: true, tier: SkyTier.light);
      await bakeSky(tester);
      // The Fire TV 4K Max draws a light frame in about 23 ms (max 65): fine at 15 fps.
      await slowWindow(tester, 23);
      expect(sky(tester).animating, isTrue);
      await slowWindow(tester, 41);
      expect(sky(tester).animating, isFalse);

      await pumpSwitcher(tester, animate: true);
      await bakeSky(tester);
      await slowWindow(tester, 14);
      await bakeSky(tester);
      expect(sky(tester).assets!.tier, SkyTier.light);
    });

    testWidgets('frame times are logged after a bake, every 10th window and on a step down', (tester) async {
      final lines = <String>[];
      final print = debugPrint;
      // Restored inside the test: the binding checks debug variables before tear-down runs.
      debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
      try {
        await pumpSwitcher(tester, animate: true, tier: SkyTier.light);
        await bakeSky(tester);
        warmUp(tester);
        final ok = [for (var i = 0; i < SkyView.framesChecked; i++) frame(8, i)];
        for (var w = 0; w < SkyView.logEvery + 1; w++) {
          sky(tester).onTimings(ok);
        }
        sky(tester).onTimings(List.filled(SkyView.framesChecked, frame(50)));
        await tester.pump();
      } finally {
        debugPrint = print;
      }
      expect(lines.first, startsWith('HomeDeck sky: baked tier=light clear/day in '));
      expect(lines.first, endsWith('moving at 15 fps'));
      final windows = lines.where((l) => l.startsWith('HomeDeck sky: tier=')).toList();
      expect(windows, hasLength(3));
      expect(windows.first, contains('tier=light fps=15'));
      expect(windows.first, contains('drawn=60.0/s'));
      expect(windows.last, contains('step down → still'));
      expect(windows.last, contains('slow=60/60'));
    });
  });

  group('top shelf', () {
    testWidgets('shows the highlighted app name; no big banner or big icon', (tester) async {
      final home = harness(tester, DeviceType.fireTv);
      await home.pump();
      final shelf = find.byType(ShelfView);
      expect(find.descendant(of: shelf, matching: find.text('Alpha')), findsOneWidget);
      await home.press(LogicalKeyboardKey.arrowRight);
      expect(find.descendant(of: shelf, matching: find.text('Beta')), findsOneWidget);
      // The gear: "Settings" only, no big gear icon in the shelf.
      await home.press(LogicalKeyboardKey.arrowRight);
      expect(find.descendant(of: shelf, matching: find.text('Settings')), findsOneWidget);
      expect(find.descendant(of: shelf, matching: find.byType(Icon)), findsNothing);
      expect(tester.widgetList<Icon>(find.byType(Icon)).where((i) => (i.size ?? 0) >= 288), isEmpty);
    });

    testWidgets('a wide banner shows small (256 x 144) above the name; a square icon is left out', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> show(TileArt? art) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: ShelfView(name: 'Netflix', art: art),
          ),
        ),
      );

      await show(TileArt(pngHeader(640, 360), wide: true));
      final banner = find.byKey(const ValueKey('shelf-banner'));
      expect(banner, findsOneWidget);
      expect(tester.getSize(banner), const Size(TopShelf.bannerWidth, TopShelf.bannerHeight));
      final name = tester.getRect(find.text('Netflix'));
      expect(tester.getRect(banner).bottom + TopShelf.bannerGap, moreOrLessEquals(name.top));
      expect(name.bottom, moreOrLessEquals(TopShelf.height));

      await show(TileArt(pngHeader(192, 192), wide: false));
      expect(banner, findsNothing);
      expect(find.byType(ArtImage), findsNothing);
      expect(find.text('Netflix'), findsOneWidget);
    });
  });
}
