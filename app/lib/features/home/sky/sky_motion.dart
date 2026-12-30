import 'dart:math' as math;

import 'sky_birds.dart';
import 'sky_specs.dart';

/// One bird slot. Each slot crosses the screen once every [period] seconds; its direction, colour and
/// path are re-rolled from a hash of the crossing number, so nothing is kept from frame to frame.
class BirdSlot {
  const BirdSlot({
    required this.index,
    required this.speed,
    required this.period,
    required this.offset,
    required this.scale,
  });

  /// Builds slot [index] from the scene's random numbers (speed 48-72 px/s, a crossing takes ~30-45 s).
  factory BirdSlot.random(int index, SkyRandom r) {
    final speed = 48 + r() * 24;
    final crossing = (SkyGeometry.width + 260) / speed;
    final period = crossing * (1.35 + r() * .5);
    return BirdSlot(
      index: index,
      speed: speed,
      period: period,
      offset: index * period * .41 + r() * 8,
      scale: .85 + r() * .4,
    );
  }

  final int index;
  final double speed;
  final double period;
  final double offset;
  final double scale;

  double get crossing => (SkyGeometry.width + 260) / speed;
}

/// Where a bird is at one moment: centre, nose tilt (radians), direction (1 = flying right), colour
/// (index in [birdLooks]) and wing frame (0 up, 1 level, 2 down).
class BirdPose {
  const BirdPose(this.x, this.y, this.rotation, this.direction, this.colour, this.frame);

  final double x;
  final double y;
  final double rotation;
  final int direction;
  final int colour;
  final int frame;
}

/// Pure functions of time for everything that moves in the sky.
abstract final class SkyMotion {
  /// Birds stay between these heights: below the clock, above the dock.
  static const birdTop = 275.0;
  static const birdLowest = 610.0;

  /// [slot]'s pose at [t] seconds, or null while it is between crossings. About 1.3 s of wing flaps,
  /// then a glide; about half the crossings swoop down towards the hills and back up.
  static BirdPose? bird(BirdSlot slot, double t) {
    final t0 = t + slot.offset;
    final cycle = (t0 / slot.period).floor();
    final tau = t0 - cycle * slot.period;
    if (tau > slot.crossing) return null;
    final hk = cycle * 97 + slot.index * 13;
    final direction = SkyRandom.hash(hk + 1) < .5 ? 1 : -1;
    final colour = (SkyRandom.hash(hk + 2) * birdLooks.length).floor();
    final baseY = birdTop + SkyRandom.hash(hk + 3) * 190;
    final swoop = SkyRandom.hash(hk + 4) < .55;
    final swoopX = 650 + SkyRandom.hash(hk + 5) * 850;
    (double, double) at(double u) {
      final x = direction > 0 ? -130 + slot.speed * u : SkyGeometry.width + 130 - slot.speed * u;
      var y = baseY + 20 * math.sin(u * .45 + slot.index);
      if (swoop) {
        final d = (x - swoopX) / 300;
        y += 170 * math.exp(-d * d);
      }
      return (x, math.min(y, birdLowest));
    }

    final (x, y) = at(tau);
    final (x2, y2) = at(tau + .1);
    final rotation = math.atan2(y2 - y, (x2 - x).abs()) * .8 * direction;
    final phase = (tau + slot.index * .7) % 3.4;
    final frame = phase < 1.3 ? const [0, 1, 2, 1][(phase * 7).floor() % 4] : 1;
    return BirdPose(x, y, rotation, direction, colour, frame);
  }

  /// Storm lightning at [t]: a soft glow inside the clouds, at most two flicks every 11 s (and none in
  /// about a third of them). Returns (strength 0-1, x) or null when dark.
  static (double, double)? lightning(double t) {
    const period = 11.0;
    final i = (t / period).floor();
    final h = SkyRandom.hash(i);
    if (h < .3) return null;
    final d = t - i * period - (3 + h * 6);
    double f = 0;
    if (d >= 0 && d < .14) {
      f = 1 - d / .14;
    } else if (d >= .26 && d < .7) {
      f = .8 * (1 - (d - .26) / .44);
    }
    return f > 0 ? (f, 300 + SkyRandom.hash(i + 99) * 1300) : null;
  }

  /// `a mod n` that is never negative.
  static double wrap(double a, double n) => ((a % n) + n) % n;
}
