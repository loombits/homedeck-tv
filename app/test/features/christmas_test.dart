import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/sky_scene.dart';
import 'package:homedeck/domain/weather_reading.dart';
import 'package:homedeck/features/home/christmas/christmas_assets.dart';
import 'package:homedeck/features/home/christmas/christmas_motion.dart';
import 'package:homedeck/features/home/christmas/christmas_specs.dart';
import 'package:homedeck/features/home/sky/sky_motion.dart';
import 'package:homedeck/features/home/sky/sky_specs.dart';

const times = [SkyTime.day, SkyTime.sunrise, SkyTime.sunset, SkyTime.night];

Iterable<SkyScene> allScenes() sync* {
  for (final time in times) {
    for (final kind in WeatherKind.values) {
      yield SkyScene(kind: kind, time: time);
    }
  }
}

void main() {
  group('what each weather shows', () {
    test('a clear sky has no clouds, day or night', () {
      expect(ChristmasLook.cloudLayers(WeatherKind.clear), isEmpty);
    });

    test('half as many clouds as the original sky: partly 3, overcast 5, rain 6, storm 6, snow 3, fog 1', () {
      int count(WeatherKind k) => ChristmasLook.cloudLayers(k).fold(0, (n, l) => n + l.count);
      int original(WeatherKind k) =>
          SkyConditionSpec.of(k).layers.whereType<CloudLayerSpec>().fold(0, (n, l) => n + l.count);
      expect(
        {for (final k in WeatherKind.values) k: count(k)},
        {
          WeatherKind.clear: 0,
          WeatherKind.partly: 3,
          WeatherKind.overcast: 5,
          WeatherKind.rain: 6,
          WeatherKind.storm: 6,
          WeatherKind.snow: 3,
          WeatherKind.fog: 1,
        },
      );
      for (final k in WeatherKind.values) {
        if (k == WeatherKind.clear) continue;
        expect(count(k), lessThanOrEqualTo((original(k) / 2).ceil() + 1), reason: k.name);
      }
    });

    test('clouds are white or neutral grey only; dark only in rain and storms', () {
      for (final night in [false, true]) {
        for (final k in WeatherKind.values) {
          final colours = ChristmasLook.cloudColours(k, night);
          for (final c in colours) {
            expect(c.r, c.g, reason: '${k.name} night=$night');
            expect(c.g, c.b, reason: '${k.name} night=$night');
          }
          final front = colours.first.r;
          if (k == WeatherKind.partly || k == WeatherKind.snow) expect(front, greaterThan(.9));
          // Lighter than before (1.5.2) so the village's reds and greens stay strong, but a storm is still
          // clearly the darkest sky.
          if (k == WeatherKind.storm) expect(front, lessThan(night ? .5 : .65));
          if (k == WeatherKind.storm || k == WeatherKind.rain) {
            expect(front, lessThan(ChristmasLook.cloudColours(WeatherKind.overcast, night).first.r));
          }
        }
      }
    });

    test('birds by day, Santa by night, never both', () {
      for (final scene in allScenes()) {
        final birds = ChristmasLook.birdsFor(scene), santa = ChristmasLook.santaFor(scene);
        expect(santa, scene.isNight, reason: '$scene');
        if (scene.isNight) expect(birds, 0, reason: '$scene');
        if (!scene.isNight) {
          expect(birds, switch (scene.kind) {
            WeatherKind.clear || WeatherKind.partly => 6,
            WeatherKind.overcast => 3,
            WeatherKind.storm => 0,
            _ => 2,
          }, reason: '$scene');
        }
      }
    });

    test('northern lights only on clear nights, sun rays and snow glints only when the sky is clear-ish', () {
      for (final scene in allScenes()) {
        final clearish = scene.kind == WeatherKind.clear || scene.kind == WeatherKind.partly;
        expect(ChristmasLook.auroraFor(scene), scene.isNight && clearish, reason: '$scene');
        expect(ChristmasLook.sunFor(scene), !scene.isNight && clearish, reason: '$scene');
        expect(ChristmasLook.glintsFor(scene), clearish, reason: '$scene');
      }
    });
  });

  group('motion', () {
    test('a bird flaps wings up and down, then glides with them open (never folded)', () {
      final slot = BirdSlot.random(0, SkyRandom(1));
      final seen = <int>{};
      var glideFrames = 0;
      for (var t = 0.0; t < 120; t += 1 / 30) {
        final wing = ChristmasMotion.wing(slot, t);
        expect(wing, anyOf(0, 1));
        seen.add(wing);
        final t0 = t + slot.offset;
        final phase = (t0 - (t0 / slot.period).floor() * slot.period + slot.index * .7) % 3.4;
        if (phase >= 1.43) {
          expect(wing, 0, reason: 'gliding at $t');
          glideFrames++;
        }
      }
      expect(seen, {0, 1});
      expect(glideFrames, greaterThan(0));
    });

    test('Santa crosses the whole sky in 26 s and comes round again', () {
      final xs = [for (var t = 0.0; t < 26; t += .25) ChristmasMotion.santa(t).$1];
      expect(xs.reduce(math.min), lessThan(-300));
      expect(xs.reduce(math.max), greaterThan(SkyGeometry.width + 300));
      expect(ChristmasMotion.santa(3), ChristmasMotion.santa(29));
      for (var t = 0.0; t < 26; t += .5) {
        final (_, y) = ChristmasMotion.santa(t);
        expect(y, inInclusiveRange(150, 280), reason: 'below the clock corner, above the village');
      }
    });

    test('Santa flies one smooth arc with no corner, leaning gently with it', () {
      const step = 1 / 30;
      double? lastSlope;
      for (var t = 0.0; t < 26; t += step) {
        final (x0, y0) = ChristmasMotion.santa(t);
        final (x1, y1) = ChristmasMotion.santa(t + step);
        if (x1 < x0) {
          lastSlope = null; // the wrap back to the start, off screen
          continue;
        }
        final slope = (y1 - y0) / (x1 - x0);
        if (lastSlope != null) expect((slope - lastSlope).abs(), lessThan(.01), reason: 't=$t');
        lastSlope = slope;
        expect(ChristmasMotion.santaBank(t).abs(), lessThan(6 * math.pi / 180));
      }
    });

    test('the galloping team bends without tearing: the sleigh is still and the reins stay joined', () {
      for (var t = 0.0; t < .9; t += .05) {
        expect(ChristmasMotion.santaBend(20, 90, t).$1, 0);
        expect(ChristmasMotion.santaBend(20, 90, t).$2, 0);
        // Along the reins, one px on in the drawing is about one px on in the sky.
        for (final (y, from, to) in [(86.0, 90.0, 122.0), (69.0, 166.0, 195.0), (53.0, 240.0, 270.0)]) {
          for (var x = from; x < to; x++) {
            final (ax, ay) = ChristmasMotion.santaBend(x, y, t);
            final (bx, by) = ChristmasMotion.santaBend(x + 1, y, t);
            expect((bx - ax).abs(), lessThan(.35), reason: 'x=$x y=$y t=$t');
            expect((by - ay).abs(), lessThan(.35), reason: 'x=$x y=$y t=$t');
          }
        }
      }
      final (gx, _) = ChristmasMotion.santaBend(168, 105, .1);
      final (hx, _) = ChristmasMotion.santaBend(168, 105, .55);
      expect((gx - hx).abs(), greaterThan(5)); // the legs really move
    });

    test('loops stay in range', () {
      for (var t = 0.0; t < 60; t += .1) {
        final up = ChristmasMotion.headUp(t, 13, 0);
        expect(up, inInclusiveRange(0, 1));
        expect(ChristmasMotion.flicker(t, 2.2, 0), inInclusiveRange(.55, 1));
        final (a, s, _) = ChristmasMotion.glint(t, 5, 1);
        expect(a, inInclusiveRange(0, 1));
        expect(s, inInclusiveRange(.3, 1));
        final (ka, _, _, ks) = ChristmasMotion.smoke(t, 1);
        expect(ka, inInclusiveRange(0, .75));
        expect(ks, inInclusiveRange(.5, 2.4));
      }
    });

    test('the deer graze part of the time and look up the rest', () {
      final ups = [for (var t = 0.0; t < 13; t += .1) ChristmasMotion.headUp(t, 13, 0)];
      expect(ups.where((u) => u == 1).length, greaterThan(40));
      expect(ups.where((u) => u == 0).length, greaterThan(40));
    });
  });

  group('scene layout', () {
    testWidgets('every scene: clouds as the weather says, birds only by day, rain and snow only in that weather', (
      tester,
    ) async {
      for (final scene in allScenes()) {
        for (final tier in SkyTier.values) {
          final picture = ChristmasSprites.record(8, 8, (_) {});
          final a = ChristmasAssets.build(scene, tier, picture);
          final layers = ChristmasLook.cloudLayers(scene.kind);
          final expected = tier == SkyTier.full
              ? layers.fold(0, (n, l) => n + l.count)
              : (layers.isEmpty ? 0 : layers.last.count);
          expect(a.cloudCount, expected, reason: '$scene $tier');
          expect(a.birds.length, ChristmasLook.birdsFor(scene), reason: '$scene');
          expect(a.rain != null, scene.kind == WeatherKind.rain || scene.kind == WeatherKind.storm, reason: '$scene');
          expect(a.snow != null, scene.kind == WeatherKind.snow, reason: '$scene');
          expect(a.stars.isNotEmpty, scene.isNight && SkyConditionSpec.of(scene.kind).stars > 0, reason: '$scene');
          expect(a.baked, tier == SkyTier.light);
          a.dispose();
        }
      }
    });

    testWidgets('a paper cloud sits inside its picture with room for its shadow', (tester) async {
      final (image, w, dy) = ChristmasAssets.paperCloud(
        320,
        100,
        SkyRandom(3),
        ChristmasLook.cloudColours(WeatherKind.partly, false),
        night: false,
      );
      expect(w, 320);
      expect(image.width, 320 + 2 * ChristmasAssets.cloudPad);
      expect(dy, greaterThanOrEqualTo(ChristmasAssets.cloudPad));
      expect(image.height, greaterThan(100 + ChristmasAssets.cloudPad));
      image.dispose();
    });
  });
}
