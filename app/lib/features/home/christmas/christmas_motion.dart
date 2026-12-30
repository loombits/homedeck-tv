import 'dart:math' as math;

import '../sky/sky_motion.dart';
import 'christmas_specs.dart';

/// Pure functions of time for what moves in Christmas Wonderland (the mock-up's CSS animations as maths),
/// so a frame needs no state and Reduced motion is simply one fixed time.
abstract final class ChristmasMotion {
  static const _tau = math.pi * 2;

  /// 0 → 1 → 0 smoothly over [period] s (CSS ease-in-out, alternate).
  static double swing(double t, double period, [double offset = 0]) => .5 - .5 * math.cos(_tau * (t + offset) / period);

  /// Where [t] is in a loop of [period] s started [offset] s earlier, 0-1.
  static double loop(double t, double period, [double offset = 0]) => SkyMotion.wrap(t + offset, period) / period;

  /// Linear steps between keyframes [(position 0-1, value)], eased within each step like CSS ease-in-out.
  static double keys(double u, List<(double, double)> frames, {bool ease = true}) {
    for (var i = 1; i < frames.length; i++) {
      final (p1, v1) = frames[i];
      if (u <= p1) {
        final (p0, v0) = frames[i - 1];
        var k = p1 > p0 ? (u - p0) / (p1 - p0) : 1.0;
        if (ease) k = k * k * (3 - 2 * k);
        return v0 + (v1 - v0) * k;
      }
    }
    return frames.last.$2;
  }

  /// Lantern flicker, 0.55-1.
  static double flicker(double t, double period, double offset) => keys(loop(t, period, offset), const [
    (0, .55),
    (.2, .9),
    (.35, .65),
    (.55, 1),
    (.7, .6),
    (.85, .85),
    (1, .55),
  ], ease: false);

  /// Slow pulse: (alpha .45-.85, scale .92-1.08).
  static (double, double) pulse(double t, double period) {
    final k = swing(t, period);
    return (.45 + .4 * k, .92 + .16 * k);
  }

  /// Tree lights and stars: (alpha .15-1, scale .6-1.15).
  static (double, double) twinkle(double t, double period, double offset) {
    final k = swing(t, period, offset);
    return (.15 + .85 * k, .6 + .55 * k);
  }

  /// A snow glint: (alpha, scale, turn in radians); dark for most of its loop.
  static (double, double, double) glint(double t, double period, double offset) {
    final u = loop(t, period, offset);
    if (u < .7) return (0, .3, 0);
    final alpha = keys(u, const [(.7, 0), (.8, 1), (.9, .2), (1, 0)]);
    final scale = keys(u, const [(.7, .3), (.8, 1), (.9, .5), (1, .3)]);
    final turn = keys(u, const [(.7, 0), (.8, math.pi / 4), (.9, math.pi / 2), (1, math.pi / 2)]);
    return (alpha, scale, turn);
  }

  /// Magic dust rising from the tree: (alpha, dx, dy).
  static (double, double, double) dust(double t, double period, double offset) {
    final u = loop(t, period, offset);
    final e = 1 - (1 - u) * (1 - u);
    final alpha = u < .15 ? u / .15 : 1 - (u - .15) / .85;
    return (alpha, 18 * e, -170 * e);
  }

  /// A puff of chimney smoke: (alpha, dx, dy, scale).
  static (double, double, double, double) smoke(double t, double offset) {
    final u = loop(t, 6, offset);
    final e = 1 - (1 - u) * (1 - u);
    final alpha = u < .2 ? .75 * u / .2 : .75 * (1 - (u - .2) / .8);
    return (alpha, 34 * e, -160 * e, .5 + 1.9 * e);
  }

  /// Northern lights: (alpha, dx, stretch) on a 22 s swing.
  static (double, double, double) aurora(double t) {
    final k = swing(t, 22);
    return (.35 + .35 * k, -40 + 90 * k, 1 + .18 * k);
  }

  /// A shooting star every 13 s: (alpha, distance along its path 0-1), or null while there is none.
  static (double, double)? shootingStar(double t) {
    final u = loop(t, 13, 4);
    if (u < .93) return null;
    final k = (u - .93) / .07;
    return (u < .94 ? (u - .93) / .01 : 1 - (u - .94) / .06, k);
  }

  /// Sun rays turn once every 160 s.
  static double rays(double t) => _tau * loop(t, 160);

  /// Deer head-up picture's opacity (the grazing one is 1 minus it): head up for 40% of the loop, a short
  /// cross-fade, grazing until 85%, then back.
  static double headUp(double t, double period, double offset) =>
      keys(loop(t, period, offset), const [(0, 1), (.40, 1), (.43, 0), (.85, 0), (.88, 1), (1, 1)], ease: false);

  /// Santa's team across the sky every 26 s: top-left of the team, design px. One smooth arc at a steady
  /// speed (rising to the middle of the sky and gently down again) with a slow swell along it, so there
  /// is no corner in the flight (1.5.3; 1.5.0 flew two straight lines).
  static (double, double) santa(double t) {
    final u = loop(t, 26, 9);
    final x = -460 + (2360 + 460) * u;
    final y = 60 - 90 * math.sin(math.pi * u) + 6 * math.sin(_tau * 3 * u);
    return (x, 200 + y);
  }

  /// How far the team leans along its arc (radians, nose up while climbing), half the path's slope.
  static double santaBank(double t) {
    final u = loop(t, 26, 9);
    final dy = -90 * math.pi * math.cos(math.pi * u) + 6 * _tau * 3 * math.cos(_tau * 3 * u);
    return .5 * math.atan2(dy, 2360 + 460);
  }

  /// How the point ([x], [y]) of the team's picture moves while the reindeer gallop (0.9 s): one smooth
  /// bend of a single drawing, so the reins flex with the reindeer and can never come apart. The team
  /// rises and falls in a wave from the sleigh (still) forward, and each reindeer's front and back legs
  /// stretch out and gather.
  static (double, double) santaBend(double x, double y, double t) {
    final u = _tau * loop(t, .9);
    final ahead = _ease01((x - 60) / 70);
    var dx = 0.0;
    var dy = -3.2 * ahead * math.sin(u - x * .024);
    for (final legs in ChristmasLook.santaLegs) {
      final down = (y - legs.y) / 24;
      final near = 1 - _ease01(((x - legs.x).abs() - 9) / 11);
      if (down <= 0 || near <= 0) continue;
      final d = math.min(down, 1.15) * near;
      final stretch = math.sin(u - legs.order * 1.75 + .6);
      dx += (legs.forward ? 7.5 : -7.5) * d * stretch;
      dy -= 2.0 * d * (1 - stretch);
    }
    return (dx, dy);
  }

  static double _ease01(double v) {
    final c = v.clamp(0.0, 1.0);
    return c * c * (3 - 2 * c);
  }

  /// The whole team's gentle rise and fall (1.8 s): (dy, turn). The sleigh and reindeer move as one
  /// piece, so the reins between them never break (1.5.3; in 1.5.0 each reindeer galloped on its own and
  /// the reins painted into the pictures came apart).
  static (double, double) sled(double t) {
    final k = swing(t, 1.8);
    return (-5 * k, -2 * math.pi / 180 * k);
  }

  /// One spark of Santa's trail (1.6 s, ten in turn): (alpha, dx, dy, scale).
  static (double, double, double, double) trail(double t, int i) {
    final u = loop(t, 1.6, i * .16);
    final e = 1 - (1 - u) * (1 - u);
    return (1 - u, -170 * e, 18 * e, 1 - .7 * e);
  }

  /// Which wing picture a bird shows: 0 wings up, 1 wings down. It flaps up and down for about 1.4 s of
  /// every 3.4 s, then glides with its wings open (up); never folded.
  static int wing(BirdSlot slot, double t) {
    final t0 = t + slot.offset;
    final tau = t0 - (t0 / slot.period).floor() * slot.period;
    final phase = (tau + slot.index * .7) % 3.4;
    if (phase >= 1.43) return 0;
    return (phase / (1.43 / 10)).floor() % 2;
  }
}
