import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../domain/sky_scene.dart';
import 'sky_motion.dart';

/// A seamless strip (hill layer or cloud bank) that drifts left at [speed] px/s from [start].
class SkyStrip {
  SkyStrip(this.image, {required this.top, required this.start, required this.speed, this.alpha = 1});

  final ui.Image image;
  final double top;
  final double start;
  final double speed;
  final double alpha;
}

/// A sprite that crosses the screen and wraps (cloud, fog band): drift [speed] px/s from [start].
class SkySprite {
  SkySprite(this.image, {required this.start, required this.y, required this.speed, this.alpha = 1, this.phase = 0});

  final ui.Image image;
  final double start;
  final double y;
  final double speed;
  final double alpha;
  final double phase;
}

/// The sun or the moon, pre-drawn with its faint rings; [x], [y] are its centre.
class SkyDisc {
  SkyDisc(this.image, {required this.x, required this.y, required this.alpha});

  final ui.Image image;
  final double x;
  final double y;
  final double alpha;
}

/// Light tier: the still landscape baked into two images at the still time, so a frame draws
/// two images instead of the sky, stars, sun or moon, bank, three hill strips, sea and fog.
/// [backSky] is opaque (sky, stars, sun or moon); [frontLand] (bank, hills, sea, fog) is see-through
/// and covers only design rows [frontTop] to [frontTop] + its height. The clouds drift between them.
class SkyBackdrop {
  SkyBackdrop({required this.backSky, required this.frontLand, required this.frontTop});

  final ui.Image backSky;
  final ui.Image frontLand;
  final double frontTop;
}

/// Particles in flat lists (x, y, speed, size, ...), so a frame allocates nothing per particle.
class SkyParticles {
  SkyParticles(this.count, int fields) : data = Float32List(count * fields);

  final int count;
  final Float32List data;
}

/// Everything one scene draws: images pre-rendered once by [SkyBaker], plus the particle and bird
/// numbers the painter turns into positions from the elapsed time. [dispose] frees the images.
/// The light tier keeps only [backdrop] in place of the sky, stars, sun, moon, bank, hills, sea and fog
/// (those are null or empty there).
class SkyAssets {
  SkyAssets({
    required this.scene,
    required this.tier,
    required this.sky,
    required this.hills,
    required this.bank,
    required this.water,
    required this.clouds,
    required this.fog,
    required this.sun,
    required this.moon,
    required this.stars,
    required this.starAlpha,
    required this.rain,
    required this.rainSlant,
    required this.snow,
    required this.birds,
    required this.lightning,
    this.backdrop,
  });

  final SkyScene scene;
  final SkyTier tier;
  final ui.Image? sky;

  /// Far, middle and near.
  final List<SkyStrip> hills;
  final SkyStrip? bank;
  final ui.Image? water;

  /// Cloud layers back to front (the light tier keeps only the nearest).
  final List<List<SkySprite>> clouds;

  /// Fog: each band is drawn twice; rain and storm have one faint mist band.
  final List<SkySprite> fog;
  final SkyDisc? sun;
  final SkyDisc? moon;

  /// Stars: x, y, alpha, twinkle speed, twinkle phase, sparkle (1 = small cross).
  final SkyParticles? stars;
  final double starAlpha;

  /// Rain, far and near layers: x, y, speed, length.
  final List<SkyParticles>? rain;
  final double rainSlant;

  /// Snow flakes in 3 size groups: x, y, speed, sway, sway speed, phase, radius.
  final List<SkyParticles>? snow;
  final List<BirdSlot> birds;
  final bool lightning;
  final SkyBackdrop? backdrop;

  bool _disposed = false;

  int get cloudCount => clouds.fold(0, (n, layer) => n + layer.length);

  int get particleCount =>
      (stars?.count ?? 0) +
      (rain?.fold<int>(0, (n, p) => n + p.count) ?? 0) +
      (snow?.fold<int>(0, (n, p) => n + p.count) ?? 0);

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final seen = <ui.Image>{};
    for (final image in [
      ?sky,
      ?water,
      ?bank?.image,
      ?backdrop?.backSky,
      ?backdrop?.frontLand,
      for (final h in hills) h.image,
      for (final layer in clouds)
        for (final c in layer) c.image,
      for (final f in fog) f.image,
      ?sun?.image,
      ?moon?.image,
    ]) {
      if (seen.add(image)) image.dispose();
    }
  }
}
