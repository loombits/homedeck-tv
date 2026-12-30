import 'dart:ui';

import '../../../domain/sky_scene.dart';
import '../../../domain/weather_reading.dart';

/// The weather sky's fixed numbers and colours, ported from the design mock-up.
/// Everything is in 1920x1080 design px.
abstract final class SkyGeometry {
  static const width = 1920.0;
  static const height = 1080.0;

  /// Width of every seamless strip (hills, cloud bank). Divisible by each hill's 4 x band count.
  static const stripWidth = 2304.0;

  /// Top of the sea strip between the near islands.
  static const water = 646.0;
  static const waterHeight = 70.0;

  /// The near hills are drawn only down to here; below it the screen is the plain background, which the
  /// shade has already reached (96% at 864 px).
  static const nearBottom = 900.0;

  /// Bird sprite sheet cell in sheet px: 112 design px, so every bird has clear space around it, drawn
  /// [birdSheetScale] times larger to stay sharp at the biggest slot scale.
  static const birdCell = 112 * birdSheetScale;
  static const birdSheetScale = 1.25;

  /// Still frame time for Reduced motion (the mock-up's stills use 6 s).
  static const stillTime = 6.0;
}

/// One hill layer (far, middle, near): curve, band pattern, drift and decoration density.
class HillSpec {
  const HillSpec({
    required this.base,
    required this.amp,
    required this.waves,
    required this.speed,
    required this.haze,
    required this.scale,
    required this.repeats,
    required this.slope,
    required this.outline,
    required this.deco,
  });

  final double base;
  final double amp;
  final List<int> waves;
  final double speed;
  final double haze;
  final double scale;
  final int repeats;
  final double slope;
  final double outline;
  final double deco;

  static const all = [
    HillSpec(
      base: 478,
      amp: 26,
      waves: [4, 7, 12],
      speed: 1.2,
      haze: .36,
      scale: .5,
      repeats: 6,
      slope: .9,
      outline: 1.6,
      deco: .5,
    ),
    HillSpec(
      base: 540,
      amp: 40,
      waves: [3, 5, 9],
      speed: 2.5,
      haze: .12,
      scale: .75,
      repeats: 3,
      slope: -.85,
      outline: 2.2,
      deco: .8,
    ),
    HillSpec(
      base: 612,
      amp: 82,
      waves: [2, 3, 7],
      speed: 4,
      haze: 0,
      scale: 1,
      repeats: 2,
      slope: .8,
      outline: 3,
      deco: 1,
    ),
  ];
}

/// Colours for one time of day. [sky] / [grey] are 4 gradient stops for a clear / fully clouded sky;
/// [palettes] are 4-colour hill palettes used in turn, one per hill.
class SkyTimeSpec {
  const SkyTimeSpec({
    required this.sky,
    required this.grey,
    required this.palettes,
    required this.bush,
    required this.mush,
    required this.line,
    required this.bank,
    required this.water,
    required this.lit,
    required this.under,
    this.sun,
    this.moon,
  });

  final List<Color> sky;
  final List<Color> grey;
  final List<List<Color>> palettes;
  final Color bush;
  final Color mush;
  final Color line;
  final Color bank;
  final Color water;
  final Color lit;
  final Color under;
  final Disc? sun;
  final Disc? moon;

  static SkyTimeSpec of(SkyTime time) => switch (time) {
    SkyTime.day => day,
    SkyTime.sunrise => sunrise,
    SkyTime.sunset => sunset,
    SkyTime.night => night,
  };

  static const day = SkyTimeSpec(
    sky: [Color(0xFF4AA6DC), Color(0xFF6FBBE4), Color(0xFF9FD2EC), Color(0xFFCFE8F1)],
    grey: [Color(0xFFB3AE98), Color(0xFFBEB9A2), Color(0xFFC9C4AD), Color(0xFFD6D1BB)],
    palettes: [
      [Color(0xFF9CCF2F), Color(0xFFF2D22E), Color(0xFFE2462B), Color(0xFF6FB52C)],
      [Color(0xFFF6D03A), Color(0xFF4FB3A0), Color(0xFFF29A33), Color(0xFF2F9B8F)],
      [Color(0xFFEE6F95), Color(0xFF9B6CC3), Color(0xFFF3A9C6), Color(0xFF7352A8)],
      [Color(0xFFF5C242), Color(0xFFEE8A2E), Color(0xFFE04F36), Color(0xFFC93A58)],
      [Color(0xFF62C3C0), Color(0xFFF3E07A), Color(0xFF8FD16A), Color(0xFF3C9FB0)],
    ],
    bush: Color(0xFFA6D44A),
    mush: Color(0xFFD9E5CF),
    line: Color(0xFF3E3C24),
    bank: Color(0xFFFFFFFF),
    water: Color(0xFF5BBAD2),
    lit: Color(0xFFFFFFFF),
    under: Color(0xFFE2EEF6),
    sun: Disc(1290, 190, 62, Color(0xFFFFF3C0)),
  );

  static const sunrise = SkyTimeSpec(
    sky: [Color(0xFF5B67B0), Color(0xFFA487BD), Color(0xFFEEAAA6), Color(0xFFFBDCAE)],
    grey: [Color(0xFF5B5D72), Color(0xFF7D7888), Color(0xFFA29497), Color(0xFFBDB0A4)],
    palettes: [
      [Color(0xFFF4A3A0), Color(0xFFF7CF92), Color(0xFFC99AD6), Color(0xFFEF8C8C)],
      [Color(0xFFF6C48D), Color(0xFFEA8F8F), Color(0xFFF7E0A6), Color(0xFFD9779A)],
      [Color(0xFFB79AD8), Color(0xFFF2B2C6), Color(0xFF8F7BC4), Color(0xFFF6D0B0)],
      [Color(0xFFF7D58E), Color(0xFFF0A07C), Color(0xFFE47F8F), Color(0xFFF9E2B0)],
    ],
    bush: Color(0xFFC7CF78),
    mush: Color(0xFFF6DFCF),
    line: Color(0xFF6A3E4C),
    bank: Color(0xFFFFE9DF),
    water: Color(0xFFA3B6DC),
    lit: Color(0xFFFFF0E6),
    under: Color(0xFFF0B2B4),
    sun: Disc(1380, 372, 78, Color(0xFFFFF0C4)),
  );

  static const sunset = SkyTimeSpec(
    sky: [Color(0xFF2A2766), Color(0xFF6D3C87), Color(0xFFD9637B), Color(0xFFFFAB68)],
    grey: [Color(0xFF3A3647), Color(0xFF5A4A5C), Color(0xFF806466), Color(0xFF9C7C6C)],
    palettes: [
      [Color(0xFFF08A3C), Color(0xFFD9475E), Color(0xFFF6C04E), Color(0xFFA63C6E)],
      [Color(0xFFE2566C), Color(0xFF8E4F9C), Color(0xFFF08F5A), Color(0xFF6D3D8C)],
      [Color(0xFFF5B25A), Color(0xFFE8743F), Color(0xFFC8415A), Color(0xFFF7D27A)],
      [Color(0xFF9B4F9E), Color(0xFFE1667A), Color(0xFF5A3A86), Color(0xFFF09A6A)],
    ],
    bush: Color(0xFFD99A4C),
    mush: Color(0xFFF2C69C),
    line: Color(0xFF4A2032),
    bank: Color(0xFFFFC9AB),
    water: Color(0xFFC47A90),
    lit: Color(0xFFFFD3BD),
    under: Color(0xFFE5909F),
    sun: Disc(1250, 368, 92, Color(0xFFFFD27A)),
  );

  static const night = SkyTimeSpec(
    sky: [Color(0xFF060B26), Color(0xFF0E1A47), Color(0xFF1F2D64), Color(0xFF33437C)],
    grey: [Color(0xFF0C0F1A), Color(0xFF141A28), Color(0xFF1E2534), Color(0xFF2A3242)],
    palettes: [
      [Color(0xFF2C3F86), Color(0xFF3C5AA8), Color(0xFF24346E), Color(0xFF4A3F8E)],
      [Color(0xFF1F5378), Color(0xFF2C6E8E), Color(0xFF1A4466), Color(0xFF33508A)],
      [Color(0xFF41306E), Color(0xFF5A4290), Color(0xFF2D2A64), Color(0xFF3B5196)],
      [Color(0xFF24497A), Color(0xFF3A3A86), Color(0xFF1D3A66), Color(0xFF46609E)],
    ],
    bush: Color(0xFF2F5A70),
    mush: Color(0xFF4F6C92),
    line: Color(0xFF070B1E),
    bank: Color(0xFF34447A),
    water: Color(0xFF1C3A68),
    lit: Color(0xFF3A4777),
    under: Color(0xFF2A345C),
    moon: Disc(1260, 190, 50, Color(0xFFF4EFD8)),
  );
}

/// A sun or moon: centre, radius and colour in design px.
class Disc {
  const Disc(this.x, this.y, this.r, this.color);

  final double x;
  final double y;
  final double r;
  final Color color;
}

/// One sky cloud layer: [count] clouds of about [w] x [h], centred between [y0] and [y1], drifting at
/// [speed] px/s with opacity [alpha].
class CloudLayerSpec {
  const CloudLayerSpec(this.count, this.w, this.h, this.y0, this.y1, this.speed, [this.alpha = 1]);

  final int count;
  final double w;
  final double h;
  final double y0;
  final double y1;
  final double speed;
  final double alpha;
}

/// Rain: far and near drop counts, fall speed (px/s) and slant (x per y).
class RainSpec {
  const RainSpec(this.far, this.near, this.speed, this.slant);

  final int far;
  final int near;
  final double speed;
  final double slant;
}

/// How a weather kind changes the time-of-day colours, and what it adds.
class SkyConditionSpec {
  const SkyConditionSpec({
    required this.grey,
    required this.sun,
    required this.stars,
    required this.cloudDark,
    required this.layers,
    this.dark = 0,
    this.lift = 0,
    this.mist = false,
    this.snowy = false,
    this.rain,
    this.lightning = false,
    this.snow = 0,
    this.fog = 0,
  });

  /// How far the sky and hills move to muted colours (0-1).
  final double grey;

  /// Sun and star visibility (0-1).
  final double sun;
  final double stars;
  final double cloudDark;
  final List<CloudLayerSpec?> layers;
  final double dark;
  final double lift;
  final bool mist;
  final bool snowy;
  final RainSpec? rain;
  final bool lightning;
  final int snow;
  final int fog;

  static SkyConditionSpec of(WeatherKind kind) => switch (kind) {
    WeatherKind.clear => clear,
    WeatherKind.partly => partly,
    WeatherKind.overcast => overcast,
    WeatherKind.rain => rainy,
    WeatherKind.storm => storm,
    WeatherKind.snow => snowing,
    WeatherKind.fog => foggy,
  };

  static const clear = SkyConditionSpec(
    grey: 0,
    sun: 1,
    stars: 1,
    cloudDark: 0,
    layers: [CloudLayerSpec(2, 300, 90, 90, 260, 4), null, null],
  );
  static const partly = SkyConditionSpec(
    grey: .12,
    sun: .95,
    stars: .65,
    cloudDark: 0,
    layers: [CloudLayerSpec(3, 320, 100, 70, 220, 3), CloudLayerSpec(2, 460, 130, 150, 300, 6), null],
  );
  static const overcast = SkyConditionSpec(
    grey: .85,
    sun: .2,
    stars: 0,
    cloudDark: .3,
    layers: [
      CloudLayerSpec(4, 1000, 220, -40, 120, 3),
      CloudLayerSpec(4, 1100, 240, 60, 240, 5),
      CloudLayerSpec(2, 1200, 240, 170, 300, 8),
    ],
  );
  static const rainy = SkyConditionSpec(
    grey: .92,
    sun: 0,
    stars: 0,
    cloudDark: .5,
    dark: .12,
    mist: true,
    layers: [
      CloudLayerSpec(4, 1000, 220, -40, 120, 4),
      CloudLayerSpec(4, 1100, 240, 60, 240, 6),
      CloudLayerSpec(3, 1200, 240, 170, 320, 10),
    ],
    rain: RainSpec(80, 50, 560, .14),
  );
  static const storm = SkyConditionSpec(
    grey: 1,
    sun: 0,
    stars: 0,
    cloudDark: .75,
    dark: .36,
    mist: true,
    layers: [
      CloudLayerSpec(5, 1000, 220, -50, 120, 5),
      CloudLayerSpec(4, 1100, 240, 50, 240, 8),
      CloudLayerSpec(3, 1250, 250, 160, 320, 12),
    ],
    rain: RainSpec(110, 70, 720, .22),
    lightning: true,
  );
  static const snowing = SkyConditionSpec(
    grey: .55,
    sun: .15,
    stars: 0,
    cloudDark: .12,
    lift: .12,
    snowy: true,
    layers: [CloudLayerSpec(3, 900, 210, -30, 130, 3), CloudLayerSpec(3, 1000, 220, 70, 250, 5), null],
    snow: 110,
  );
  static const foggy = SkyConditionSpec(
    grey: .7,
    sun: .4,
    stars: .08,
    cloudDark: .15,
    lift: .16,
    layers: [CloudLayerSpec(2, 700, 170, 60, 200, 3, .6), null, null],
    fog: 3,
  );
}

/// Colour helpers matching the mock-up's `mix` and `lum`.
Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

Color luminanceGrey(Color c) {
  final l = (.3 * c.r + .59 * c.g + .11 * c.b).clamp(0.0, 1.0);
  return Color.from(alpha: 1, red: l, green: l, blue: l);
}

/// The mock-up's seeded random numbers (mulberry32), so a given scene always draws the same hills.
class SkyRandom {
  SkyRandom(int seed) : _state = seed & _mask;

  static const _mask = 0xFFFFFFFF;
  int _state;

  double call() {
    _state = (_state + 0x6D2B79F5) & _mask;
    var t = _imul(_state ^ (_state >> 15), 1 | _state);
    t = ((t + _imul(t ^ (t >> 7), 61 | t)) & _mask) ^ t;
    return ((t ^ (t >> 14)) & _mask) / 4294967296;
  }

  static int _imul(int a, int b) => (a * b) & _mask;

  /// A stable seed from a name (FNV-1a), e.g. "rain/day".
  static int seedOf(String name) {
    var h = 2166136261;
    for (final unit in name.codeUnits) {
      h = _imul(h ^ unit, 16777619);
    }
    return h;
  }

  /// One number in [0, 1) for integer [n] (the mock-up's `hash1`), used for per-crossing bird choices.
  static double hash(int n) {
    final r = SkyRandom(n * 7919 + 13);
    r();
    return r();
  }
}
