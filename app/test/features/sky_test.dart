import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/sky_scene.dart';
import 'package:homedeck/domain/weather_reading.dart';
import 'package:homedeck/features/home/sky/sky_assets.dart';
import 'package:homedeck/features/home/sky/sky_baker.dart';
import 'package:homedeck/features/home/sky/sky_birds.dart';
import 'package:homedeck/features/home/sky/sky_motion.dart';
import 'package:homedeck/features/home/sky/sky_painter.dart';
import 'package:homedeck/features/home/sky/sky_specs.dart';

void main() {
  test('every weather x time of day bakes and paints (full and light tier)', () {
    for (final kind in WeatherKind.values) {
      for (final time in SkyTime.values) {
        for (final tier in SkyTier.values) {
          final assets = SkyBaker.bake(SkyScene(kind: kind, time: time, moonPhase: .3), tier: tier);
          final recorder = ui.PictureRecorder();
          SkyPainter.paintScene(ui.Canvas(recorder), const ui.Size(1920, 1080), assets, 12.5);
          recorder.endRecording().dispose();
          if (tier == SkyTier.full) {
            expect(assets.hills, hasLength(3), reason: '$kind/$time');
          } else {
            expect(assets.backdrop, isNotNull, reason: '$kind/$time');
          }
          expect(assets.birds, hasLength(SkyScene(kind: kind, time: time).birdSlots), reason: '$kind/$time');
          assets.dispose();
        }
      }
    }
  });

  test('light tier keeps only the nearest cloud layer and half the drops', () {
    SkyAssets bake(WeatherKind kind, SkyTier tier, [SkyTime time = SkyTime.day]) =>
        SkyBaker.bake(SkyScene(kind: kind, time: time), tier: tier);
    final full = bake(WeatherKind.storm, SkyTier.full), light = bake(WeatherKind.storm, SkyTier.light);
    expect(full.clouds, hasLength(3));
    expect(light.clouds, hasLength(1));
    // The nearest layer: the same speeds as the full tier's last layer.
    expect(light.clouds.single.length, full.clouds.last.length);
    expect(full.rain!.map((p) => p.count), [110, 70]);
    expect(light.rain!.map((p) => p.count), [55, 35]);
    final night = bake(WeatherKind.clear, SkyTier.full, SkyTime.night);
    final lightNight = bake(WeatherKind.clear, SkyTier.light, SkyTime.night);
    // Light tier stars are baked into the back sky, so no star particles are left to draw.
    expect(lightNight.stars, isNull);
    expect(lightNight.backdrop, isNotNull);
    // A single cloud layer (clear sky) is kept.
    expect(bake(WeatherKind.clear, SkyTier.light).clouds, hasLength(1));
    for (final a in [full, light, night, lightNight]) {
      a.dispose();
    }
  });

  test('drizzle halves the drops and heavy rain adds 30%', () {
    final drizzle = SkyBaker.bake(const SkyScene(kind: WeatherKind.rain, time: SkyTime.day, rainAmount: .5));
    final heavy = SkyBaker.bake(const SkyScene(kind: WeatherKind.rain, time: SkyTime.day, rainAmount: 1.3));
    expect(drizzle.rain!.map((p) => p.count), [40, 25]);
    expect(heavy.rain!.map((p) => p.count), [104, 65]);
    drizzle.dispose();
    heavy.dispose();
  });

  test('birds fly from both sides, stay between the clock and the tiles, and flap then glide', () {
    final r = SkyRandom(1);
    final slots = [for (var k = 0; k < 5; k++) BirdSlot.random(k, r)];
    final directions = <int>{};
    final frames = <int>{};
    final looks = <int>{};
    for (var t = 0.0; t < 600; t += .5) {
      for (final slot in slots) {
        final pose = SkyMotion.bird(slot, t);
        if (pose == null) continue;
        directions.add(pose.direction);
        frames.add(pose.frame);
        expect(pose.y, inInclusiveRange(SkyMotion.birdTop - 20, SkyMotion.birdLowest));
        expect(pose.colour, inInclusiveRange(0, birdLooks.length - 1));
        looks.add(pose.colour);
      }
    }
    expect(directions, {1, -1});
    expect(frames, {0, 1, 2});
    expect(looks, hasLength(birdLooks.length), reason: 'every bird gets its turn');
    // Pure function of time: the same moment gives the same pose.
    final a = SkyMotion.bird(slots[0], 42), b = SkyMotion.bird(slots[0], 42);
    expect(a?.x, b?.x);
  });

  test('every bird fills its sheet cell but keeps clear of the edges (no slivers beside the next bird)', () async {
    final sheet = SkyBaker.birdSheet;
    final cell = SkyGeometry.birdCell.round();
    expect((sheet.width, sheet.height), (cell * 3, cell * 2 * birdLooks.length));
    final pixels = (await sheet.toByteData())!;
    for (var row = 0; row < birdLooks.length * 2; row++) {
      for (var column = 0; column < 3; column++) {
        var margin = cell, painted = 0;
        for (var y = 0; y < cell; y++) {
          for (var x = 0; x < cell; x++) {
            final alpha = pixels.getUint8(((row * cell + y) * sheet.width + column * cell + x) * 4 + 3);
            if (alpha == 0) continue;
            painted++;
            margin = [margin, x, y, cell - 1 - x, cell - 1 - y].reduce(math.min);
          }
        }
        expect(margin, greaterThanOrEqualTo(4), reason: 'row $row, frame $column');
        expect(painted, greaterThan(cell * cell ~/ 8), reason: 'row $row, frame $column');
      }
    }
  });

  test('lightning is a soft glow, at most two flicks per 11 s', () {
    var lit = 0;
    for (var t = 0.0; t < 110; t += .02) {
      final flash = SkyMotion.lightning(t);
      if (flash == null) continue;
      lit++;
      expect(flash.$1, inInclusiveRange(0, 1));
    }
    // Under 0.6 s of glow per 11 s period.
    expect(lit * .02, lessThan(10 * .6));
  });

  test('a change of weather or time of day recolours the landscape but keeps its shape', () {
    final clear = SkyBaker.bake(const SkyScene(kind: WeatherKind.clear, time: SkyTime.day));
    final rain = SkyBaker.bake(const SkyScene(kind: WeatherKind.rain, time: SkyTime.night));
    for (var i = 0; i < 3; i++) {
      expect(rain.hills[i].top, clear.hills[i].top);
      expect(rain.hills[i].start, clear.hills[i].start);
      expect(rain.hills[i].image.height, clear.hills[i].image.height);
    }
    expect(rain.bank!.start, clear.bank!.start);
    clear.dispose();
    rain.dispose();
  });

  test('a bake job goes piece by piece and a cancelled one frees what it made', () {
    final job = SkyBakeJob(const SkyScene(kind: WeatherKind.overcast, time: SkyTime.day), SkyTier.full);
    var pieces = 1;
    while (!job.step()) {
      pieces++;
    }
    expect(pieces, greaterThanOrEqualTo(6));
    job.result!.dispose();
    final cancelled = SkyBakeJob(const SkyScene(kind: WeatherKind.snow, time: SkyTime.day), SkyTier.full)
      ..step()
      ..step()
      ..cancel();
    expect(cancelled.step(), isTrue);
    expect(cancelled.result, isNull);
  });

  test('light tier bakes a back sky and a front land and paints without the strip images', () {
    for (final kind in [WeatherKind.clear, WeatherKind.fog, WeatherKind.storm, WeatherKind.snow]) {
      final scene = SkyScene(kind: kind, time: SkyTime.night, moonPhase: .3);
      final full = SkyBaker.bake(scene);
      final light = SkyBaker.bake(scene, tier: SkyTier.light);
      final b = light.backdrop!;
      // The strip images are freed once the backdrop is made.
      expect(light.sky, isNull, reason: '$kind');
      expect(light.bank, isNull);
      expect(light.water, isNull);
      expect(light.hills, isEmpty);
      expect(light.fog, isEmpty);
      expect(light.sun, isNull);
      expect(light.moon, isNull);
      // The back sky matches the full tier's sky; the front land covers only the rows the bank, hills,
      // sea and fog reach, from above the bank down to no lower than the screen.
      expect(b.backSky.width, 1920);
      expect(b.backSky.height, full.sky!.height);
      expect(b.frontLand.width, 1920);
      expect(b.frontTop, lessThanOrEqualTo(full.bank!.top));
      expect(b.frontTop, greaterThan(0));
      expect(b.frontTop + b.frontLand.height, lessThanOrEqualTo(SkyGeometry.height));
      expect(b.frontTop + b.frontLand.height, greaterThanOrEqualTo(full.hills[2].top + full.hills[2].image.height));
      final recorder = ui.PictureRecorder();
      SkyPainter.paintScene(ui.Canvas(recorder), const ui.Size(1920, 1080), light, 3);
      recorder.endRecording().dispose();
      full.dispose();
      light.dispose();
    }
  });

  test('a light tier bake cancelled after the backdrop pieces frees each image once', () {
    final job = SkyBakeJob(const SkyScene(kind: WeatherKind.rain, time: SkyTime.day), SkyTier.light);
    var pieces = 1;
    while (!job.step()) {
      pieces++;
    }
    // The full tier's pieces plus the back sky and the front land.
    expect(pieces, greaterThanOrEqualTo(8));
    job.result!.dispose();
    final cancelled = SkyBakeJob(const SkyScene(kind: WeatherKind.rain, time: SkyTime.day), SkyTier.light);
    for (var i = 0; i < pieces - 1; i++) {
      cancelled.step();
    }
    expect(cancelled.done, isFalse);
    cancelled.cancel();
    expect(cancelled.result, isNull);
  });

  test('south of the equator the moon shadow is mirrored', () {
    final north = SkyBaker.moonShadow(50, .25)!, south = SkyBaker.moonShadow(50, .25, southern: true)!;
    expect(north.contains(const ui.Offset(-20, 0)), isTrue);
    expect(south.contains(const ui.Offset(20, 0)), isTrue);
    expect(south.contains(const ui.Offset(-20, 0)), isFalse);
  });

  test('the moon shadow covers the left at first quarter and nothing at full moon', () {
    expect(SkyBaker.moonShadow(50, .5), isNull);
    final quarter = SkyBaker.moonShadow(50, .25)!;
    expect(quarter.contains(const ui.Offset(-20, 0)), isTrue);
    expect(quarter.contains(const ui.Offset(20, 0)), isFalse);
    final waning = SkyBaker.moonShadow(50, .75)!;
    expect(waning.contains(const ui.Offset(20, 0)), isTrue);
  });
}
