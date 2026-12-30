import 'dart:ui';

import '../../../domain/sky_scene.dart';
import '../../../domain/weather_reading.dart';
import '../sky/sky_specs.dart';

/// Christmas Wonderland's fixed numbers, ported from the design mock-ups.
/// All in 1920x1080 design px.
abstract final class ChristmasLook {
  // ---------- assets ----------

  static const assetDir = 'assets/christmas';

  /// Bird sheet: 6 species x 2 directions (rows: species x 2, +1 when flying left, mirrored), 2 wing
  /// frames (columns: wings up, wings down). Each bird is [birdWidth] px wide in its [birdCell] cell,
  /// with its soft shadow baked in. [birdAnchor] is the point that follows the flight path.
  static const birdSpecies = ['Cardinal', 'Goldfinch', 'Bluebird', 'House sparrow', 'Robin', 'Chickadee'];
  static const birdCell = 180.0;
  static const birdWidth = 156.0;
  static const birdAnchor = Offset(90, 76);

  /// On screen a bird is this many px wide at slot scale 1 (88-130 px over the slot scales).
  static const birdShown = 104.0;

  /// Deer and Santa pictures carry [deerPad] / [santaPad] px of shadow around them (deer at 1.5x).
  static const deerScale = 1.5;
  static const deerPad = 16.0;
  static const santaPad = 14.0;

  // ---------- the village ----------

  /// Lantern glows: centre x, y and radius; they flicker.
  static const lanterns = [(445.0, 172.0, 70.0), (268.0, 262.0, 75.0), (1510.0, 152.0, 70.0), (1675.0, 262.0, 75.0)];

  /// The star on top of the big tree; it pulses.
  static const treeStar = (962.0, 345.0, 70.0);

  /// The sun's soft glow (day and golden hour, clear or partly cloudy skies).
  static const sunGlow = (1190.0, 190.0, 180.0);

  /// Sun rays: a slowly turning wheel of rays behind the sun.
  static const rays = (1190.0, 190.0, 360.0);

  /// Chimney tops; each sends up three puffs of smoke on a 6 s loop.
  static const chimneys = [
    (493.0, 512.0),
    (785.0, 518.0),
    (1148.0, 538.0),
    (1244.0, 532.0),
    (1410.0, 552.0),
    (1570.0, 565.0),
  ];

  /// Lights on the big tree, coloured in turn from [bulbs].
  static const treeLights = [
    (915.0, 420.0),
    (1000.0, 440.0),
    (890.0, 500.0),
    (960.0, 480.0),
    (1030.0, 520.0),
    (870.0, 580.0),
    (945.0, 560.0),
    (1050.0, 600.0),
    (905.0, 640.0),
    (985.0, 625.0),
    (860.0, 680.0),
    (1070.0, 670.0),
    (940.0, 700.0),
    (1015.0, 690.0),
    (935.0, 395.0),
    (985.0, 395.0),
    (925.0, 520.0),
    (1000.0, 560.0),
    (880.0, 620.0),
    (1040.0, 645.0),
    (960.0, 660.0),
    (895.0, 700.0),
  ];
  static const bulbs = [Color(0xFFFFECAA), Color(0xFFFF5A50), Color(0xFFFFC850), Color(0xFF78B4FF), Color(0xFF78F096)];

  /// The moon in the night picture; stars keep clear of it.
  static const moon = Offset(1205, 190);

  /// The three deer: picture name, left, top, shown width, and their head-up / grazing loop (period and
  /// start offset, s).
  static const deer = [
    DeerSpec('rein', 208, 604, 357, 13, 0),
    DeerSpec('doe', 1494, 752, 204, 11, 6),
    DeerSpec('reinsmall', 578, 560, 140, 9, 3),
  ];

  /// The whole team's size (the last reindeer's right edge, the drawing's height).
  static const santaWidth = 328.0, santaHeight = 143.0;

  /// The reindeer's legs in the team picture: middle of the pair (x), and the height they hang from (y).
  /// [forward]: the front pair, which reaches ahead while the back pair pushes off.
  static const santaLegs = [
    SantaLegs(116, 96, forward: false, order: 0),
    SantaLegs(168, 86, forward: true, order: 0),
    SantaLegs(188, 77, forward: false, order: 1),
    SantaLegs(241, 67, forward: true, order: 1),
    SantaLegs(262, 58, forward: false, order: 2),
    SantaLegs(314, 46, forward: true, order: 2),
  ];

  // ---------- weather ----------

  /// Cloud colours, white or neutral grey only: [front, underside, back sheet]. White on partly cloudy
  /// and snowy skies, near white when overcast or foggy, light grey in rain and mid grey in a storm (a
  /// little dimmer at night), so grey days stay bright and festive. Clouds are solid paper: drawn fully
  /// opaque (fog clouds at 60%).
  static List<Color> cloudColours(WeatherKind kind, bool night) => night
      ? switch (kind) {
          WeatherKind.clear || WeatherKind.partly => const [Color(0xFFEDEDED), Color(0xFFC9C9C9), Color(0xFFDBDBDB)],
          WeatherKind.snow => const [Color(0xFFE8E8E8), Color(0xFFC4C4C4), Color(0xFFD6D6D6)],
          WeatherKind.fog => const [Color(0xFFD6D6D6), Color(0xFFB6B6B6), Color(0xFFC6C6C6)],
          WeatherKind.overcast => const [Color(0xFFD2D2D2), Color(0xFFB2B2B2), Color(0xFFC2C2C2)],
          WeatherKind.rain => const [Color(0xFFB4B4B4), Color(0xFF929292), Color(0xFFA3A3A3)],
          WeatherKind.storm => const [Color(0xFF7E7E7E), Color(0xFF5A5A5A), Color(0xFF6C6C6C)],
        }
      : switch (kind) {
          WeatherKind.clear || WeatherKind.partly => const [Color(0xFFF6F6F6), Color(0xFFDADADA), Color(0xFFE8E8E8)],
          WeatherKind.snow => const [Color(0xFFF2F2F2), Color(0xFFD4D4D4), Color(0xFFE4E4E4)],
          WeatherKind.fog => const [Color(0xFFEAEAEA), Color(0xFFCCCCCC), Color(0xFFDBDBDB)],
          WeatherKind.overcast => const [Color(0xFFEEEEEE), Color(0xFFD0D0D0), Color(0xFFDFDFDF)],
          WeatherKind.rain => const [Color(0xFFD4D4D4), Color(0xFFB0B0B0), Color(0xFFC2C2C2)],
          WeatherKind.storm => const [Color(0xFF9C9C9C), Color(0xFF727272), Color(0xFF878787)],
        };

  /// How much of the original sky's grey veil and rain/storm darkening Christmas Wonderland uses, so a
  /// grey day stays festive.
  static const veilStrength = .4;
  static const darkStrength = .55;

  /// Cloud layers back to front: smaller than the original sky's (about half the width, so they pass
  /// behind the holly instead of covering it) and none at all on a clear sky. Counts: partly cloudy 3,
  /// overcast 5, rain 6, storm 6, snow 3, fog 1.
  static List<CloudLayerSpec> cloudLayers(WeatherKind kind) => switch (kind) {
    WeatherKind.clear => const [],
    WeatherKind.partly => const [CloudLayerSpec(2, 320, 100, 70, 220, 3), CloudLayerSpec(1, 400, 120, 150, 300, 6)],
    WeatherKind.overcast => const [
      CloudLayerSpec(2, 520, 150, 60, 200, 3),
      CloudLayerSpec(2, 580, 160, 120, 280, 5),
      CloudLayerSpec(1, 620, 170, 180, 320, 8),
    ],
    WeatherKind.rain => const [
      CloudLayerSpec(2, 520, 150, 60, 200, 4),
      CloudLayerSpec(2, 580, 160, 120, 280, 6),
      CloudLayerSpec(2, 620, 170, 180, 320, 10),
    ],
    WeatherKind.storm => const [
      CloudLayerSpec(3, 520, 150, 50, 200, 5),
      CloudLayerSpec(2, 580, 160, 110, 260, 8),
      CloudLayerSpec(1, 620, 170, 170, 320, 12),
    ],
    WeatherKind.snow => const [CloudLayerSpec(2, 500, 150, 60, 200, 3), CloudLayerSpec(1, 560, 160, 120, 280, 5)],
    WeatherKind.fog => const [CloudLayerSpec(1, 480, 140, 100, 220, 3, .6)],
  };

  /// Clouds per layer, back to front.
  static List<int> cloudCounts(WeatherKind kind) => [for (final l in cloudLayers(kind)) l.count];

  /// Birds in the sky: 6 on clear or partly cloudy days, 3 when overcast, 2 in rain, snow or fog, none in
  /// a storm. Never at night (Santa flies then).
  static int birdsFor(SkyScene scene) {
    if (scene.isNight) return 0;
    return switch (scene.kind) {
      WeatherKind.clear || WeatherKind.partly => 6,
      WeatherKind.overcast => 3,
      WeatherKind.rain || WeatherKind.snow || WeatherKind.fog => 2,
      WeatherKind.storm => 0,
    };
  }

  /// Santa flies every night, whatever the weather; never by day.
  static bool santaFor(SkyScene scene) => scene.isNight;

  /// Northern lights and a shooting star on clear and partly cloudy nights.
  static bool auroraFor(SkyScene scene) =>
      scene.isNight && (scene.kind == WeatherKind.clear || scene.kind == WeatherKind.partly);

  /// Sun rays and the sun's glow on clear and partly cloudy days and golden hours.
  static bool sunFor(SkyScene scene) =>
      !scene.isNight && (scene.kind == WeatherKind.clear || scene.kind == WeatherKind.partly);

  /// Snow glinting in the sun or moonlight: only when the sky is clear or partly cloudy.
  static bool glintsFor(SkyScene scene) => scene.kind == WeatherKind.clear || scene.kind == WeatherKind.partly;

  /// Golden hour: sunrise and sunset use the day picture with a warm glow.
  static bool golden(SkyScene scene) => scene.time == SkyTime.sunrise || scene.time == SkyTime.sunset;
}

/// One deer: [name] picks deer_{name}_0 (head up) and _1 (grazing) pictures.
class DeerSpec {
  const DeerSpec(this.name, this.left, this.top, this.width, this.period, this.offset);

  final String name;
  final double left;
  final double top;
  final double width;
  final double period;
  final double offset;
}

/// One pair of a reindeer's legs in Santa's team ([ChristmasLook.santaLegs]).
class SantaLegs {
  const SantaLegs(this.x, this.y, {required this.forward, required this.order});

  final double x, y;
  final bool forward;

  /// Which reindeer, counted from the sleigh: each gallops a little after the one ahead.
  final int order;
}
