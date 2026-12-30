import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Canvas, Color, Offset, Paint, Path, RRect, Radius, Rect;

import '../../../domain/sky_scene.dart';
import 'sky_assets.dart';
import 'sky_birds.dart';
import 'sky_motion.dart';
import 'sky_painter.dart';
import 'sky_specs.dart';

/// Pre-renders one scene into images (PictureRecorder + toImageSync), once per scene change: the sky
/// gradient with blotches, vignette and paper grain; each hill layer as a seamless 2304 px strip with
/// bands, outline, bushes, lollipop trees and snow caps; the horizon cloud bank; the sea strip; cloud,
/// fog, sun and moon sprites. Also lays out the particles and bird slots. Nothing here runs per frame.
/// The light tier then flattens the still layers into a [SkyBackdrop] and frees the rest.
abstract final class SkyBaker {
  static const _w = SkyGeometry.width;
  static const _h = SkyGeometry.height;
  static const _sw = SkyGeometry.stripWidth;
  static const _tau = math.pi * 2;

  /// Bakes the whole scene at once (tests and previews). The home screen uses [SkyBakeJob], which does
  /// the same work one piece per frame.
  static SkyAssets bake(SkyScene scene, {SkyTier tier = SkyTier.full}) {
    final job = SkyBakeJob(scene, tier);
    while (!job.step()) {}
    return job.result!;
  }

  /// The 4 sky gradient stops for [scene] (also the plain sky shown before the first bake).
  static List<Color> skyStops(SkyScene scene) {
    final c = SkyConditionSpec.of(scene.kind);
    final t = SkyTimeSpec.of(scene.time);
    var stops = [for (var i = 0; i < 4; i++) mix(t.sky[i], t.grey[i], c.grey)];
    if (c.rain != null) stops = [for (final s in stops) mix(s, const Color(0xFF5D6878), .4)];
    if (c.dark > 0) stops = [for (final s in stops) mix(s, const Color(0xFF05070C), c.dark)];
    if (c.lift > 0 && !scene.isNight) stops = [for (final s in stops) mix(s, const Color(0xFFE4E8EE), c.lift)];
    return stops;
  }

  /// The bake as a sequence of pieces; `yield null` = "continue in the next frame", the last value is
  /// the assets. Random numbers come from separate seeds: the landscape (hill shapes, bushes, trees,
  /// bank, sea) from fixed seeds, so a change of weather or time of day only recolours it; stars from
  /// their own seed; clouds, particles and birds from the weather + time of day.
  static Iterable<SkyAssets?> _steps(SkyScene scene, SkyTier tier) sync* {
    final c = SkyConditionSpec.of(scene.kind);
    final t = SkyTimeSpec.of(scene.time);
    final night = scene.isNight;
    final stops = skyStops(scene);
    final fogColour = night ? const Color(0xFF3A4358) : mix(const Color(0xFFDFE3E8), stops[3], .3);
    final foggy = c.fog > 0;

    Color tone(Color colour, double haze) {
      var x = colour;
      if (c.grey > 0) x = mix(x, mix(luminanceGrey(x), const Color(0xFF8A8670), .25), c.grey * .65);
      if (c.dark > 0) x = mix(x, const Color(0xFF0A0C12), c.dark * .9);
      if (c.snowy) x = mix(x, night ? const Color(0xFF5A6A96) : const Color(0xFFDDE4EF), .5);
      return mix(x, foggy ? fogColour : stops[3], foggy ? math.min(.85, haze + .35) : haze * (night ? .6 : 1));
    }

    final hillRandom = [for (var i = 0; i < 3; i++) SkyRandom(SkyRandom.seedOf('hill$i'))];
    final curves = [for (var i = 0; i < 3; i++) _curve(HillSpec.all[i], hillRandom[i])];
    final ranges = [for (final f in curves) _range(f)];
    final skyHeight = ranges[0].$2.ceilToDouble() + 8;
    final sky = _sky(stops, skyHeight, night, SkyRandom(SkyRandom.seedOf('sky')));
    yield null;

    final hills = <SkyStrip>[];
    for (var i = 0; i < 3; i++) {
      final spec = HillSpec.all[i];
      final r = hillRandom[i];
      final top = (ranges[i].$1 - 80 * spec.scale).floorToDouble();
      final bottom = switch (i) {
        0 => ranges[1].$2.ceilToDouble() + 8,
        1 => SkyGeometry.water + 6,
        _ => SkyGeometry.nearBottom,
      };
      final palettes = [
        for (var k = 0; k < t.palettes.length; k++)
          [for (final colour in t.palettes[(k + i) % t.palettes.length]) tone(colour, spec.haze)],
      ];
      final look = _HillLook(
        deco: i > 0 || !foggy,
        bush: tone(c.snowy ? mix(t.bush, const Color(0xFFFFFFFF), .6) : t.bush, spec.haze),
        mush: tone(c.snowy ? const Color(0xFFF4F7FB) : t.mush, spec.haze),
        mushStem: tone(mix(t.mush, const Color(0xFF7A6A50), .35), spec.haze),
        line: tone(t.line, spec.haze * .8),
        shade: night ? const Color(0xFF03050F) : const Color(0xFF1B1420),
        shadeAlpha: night ? .45 : .22,
        grain: night ? 10 : 16,
        cap: c.snowy ? const [10.0, 16.0, 24.0][i] : 0,
        capColour: tone(night ? const Color(0xFFC9D3EC) : const Color(0xFFFBFCFE), spec.haze * .6),
        capShade: tone(night ? const Color(0xFF7C8BB8) : const Color(0xFFB9C6DC), spec.haze * .6),
      );
      final start = r() * _sw;
      hills.add(
        SkyStrip(
          _hillStrip(curves[i], top, bottom, spec, palettes, r, look),
          top: top,
          start: start,
          speed: spec.speed,
        ),
      );
      yield null;
    }

    final landscape = SkyRandom(SkyRandom.seedOf('bank'));
    final bank = SkyStrip(
      _bank(tone(t.bank, 0), landscape),
      top: ranges[0].$1.roundToDouble() - 170,
      start: landscape() * _sw,
      speed: .8,
      alpha: foggy ? 1 : (night ? .55 : .92),
    );
    final water = _water(tone(t.water, 0), SkyRandom(SkyRandom.seedOf('water')));
    yield null;

    final r = SkyRandom(SkyRandom.seedOf('${scene.kind.name}/${scene.time.name}'));
    final dark = mix(t.under, const Color(0xFF2A2F3A), c.cloudDark * .8);
    final lit = mix(t.lit, mix(dark, const Color(0xFF9AA2AE), .35), c.cloudDark);
    final under = mix(t.under, const Color(0xFF1C2029), c.cloudDark * .75);
    final layers = c.layers.whereType<CloudLayerSpec>().toList();
    // Light tier: only the nearest layer drifts; the others go.
    final firstLayer = tier == SkyTier.light ? math.max(0, layers.length - 1) : 0;
    final clouds = <List<SkySprite>>[];
    for (var li = firstLayer; li < layers.length; li++) {
      final l = layers[li];
      final sprites = [
        for (var k = 0; k < 3; k++)
          _cloud((l.w * (.85 + .3 * r())).roundToDouble(), (l.h * (.85 + .3 * r())).roundToDouble(), r, lit, under),
      ];
      clouds.add([
        for (var k = 0; k < l.count; k++)
          SkySprite(
            sprites[k % 3],
            start: r() * (_w + l.w),
            y: l.y0 + r() * (l.y1 - l.y0) - l.h / 2,
            speed: l.speed * (.8 + .4 * r()),
            alpha: l.alpha,
            phase: r() * 6,
          ),
      ]);
    }
    yield null;

    final half = tier == SkyTier.light ? .5 : 1.0;
    final moonSpec = t.moon;
    SkyParticles? stars;
    if (c.stars > 0 && scene.time != SkyTime.day) {
      final sr = SkyRandom(SkyRandom.seedOf('stars/${scene.time.name}'));
      final all = <List<double>>[];
      for (var k = 0; k < (night ? 150 : 40); k++) {
        final star = [
          sr() * _w,
          sr() * (night ? 460 : 280),
          .4 + sr() * .6,
          .4 + sr() * 1.2,
          sr() * 6,
          sr() < .08 ? 1.0 : 0.0,
        ];
        if (moonSpec == null ||
            math.sqrt(math.pow(star[0] - moonSpec.x, 2) + math.pow(star[1] - moonSpec.y, 2)) > 140) {
          all.add(star);
        }
      }
      final keep = (all.length * half).round();
      stars = SkyParticles(keep, 6);
      for (var k = 0; k < keep; k++) {
        stars.data.setRange(k * 6, k * 6 + 6, all[k]);
      }
    }

    List<SkyParticles>? rain;
    final rainSpec = c.rain;
    if (rainSpec != null) {
      SkyParticles layer(int n, double speed, double lenA, double lenB) {
        final p = SkyParticles((n * scene.rainAmount * half).round(), 4);
        for (var k = 0; k < p.count; k++) {
          p.data.setAll(k * 4, [r() * _w, r() * _h, speed * (.85 + .3 * r()), lenA + r() * (lenB - lenA)]);
        }
        return p;
      }

      rain = [layer(rainSpec.far, rainSpec.speed * .75, 10, 16), layer(rainSpec.near, rainSpec.speed, 16, 26)];
    }

    List<SkyParticles>? snow;
    if (c.snow > 0) {
      // Three size groups (small far flakes to big near ones), each drawn in one call.
      final groups = [<List<double>>[], <List<double>>[], <List<double>>[]];
      final n = (c.snow * half).round();
      for (var k = 0; k < n; k++) {
        final d = r();
        final group = math.min(2, (d * 3).floor());
        groups[group].add([
          r() * _w,
          r() * _h,
          16 + d * 38,
          8 + r() * 20,
          .2 + r() * .5,
          r() * 6,
          2 + (group + .5) / 3 * 3.4,
        ]);
      }
      snow = [
        for (final g in groups) SkyParticles(g.length, 7)..data.setAll(0, [for (final f in g) ...f]),
      ];
    }

    final fog = <SkySprite>[];
    if (foggy || c.mist) {
      final band = _fog(fogColour);
      for (var k = 0; k < (foggy ? c.fog : 1); k++) {
        fog.add(
          SkySprite(
            band,
            start: r() * 2200,
            y: 380 + k * 80 + r() * 30,
            speed: 4 + r() * 6,
            alpha: foggy ? .5 + r() * .2 : .18,
          ),
        );
      }
    }

    final sunSpec = t.sun;
    final sun = sunSpec != null && c.sun > 0
        ? SkyDisc(
            _disc(sunSpec.r, mix(sunSpec.color, stops[1], 1 - c.sun), sunSpec.color, [
              (2.6, .06 * c.sun),
              (2.0, .1 * c.sun),
              (1.45, .16 * c.sun),
            ]),
            x: sunSpec.x,
            y: sunSpec.y,
            alpha: math.max(.35, c.sun),
          )
        : null;
    final moon = moonSpec != null && c.stars > 0
        ? SkyDisc(
            _disc(
              moonSpec.r,
              moonSpec.color,
              const Color(0xFFC8D2FF),
              const [(2.5, .04), (1.8, .07), (1.35, .1)],
              moonPhase: scene.moonPhase,
              southern: scene.southern,
              shadow: stops[1],
            ),
            x: moonSpec.x,
            y: moonSpec.y,
            alpha: math.max(.4, c.stars),
          )
        : null;

    final birds = [for (var k = 0; k < scene.birdSlots; k++) BirdSlot.random(k, r)];

    final assets = SkyAssets(
      scene: scene,
      tier: tier,
      sky: sky,
      hills: hills,
      bank: bank,
      water: water,
      clouds: clouds,
      fog: fog,
      sun: sun,
      moon: moon,
      stars: stars,
      starAlpha: night ? c.stars : c.stars * .2,
      rain: rain,
      rainSlant: rainSpec?.slant ?? 0,
      snow: snow,
      birds: birds,
      lightning: c.lightning,
    );
    if (tier == SkyTier.full) {
      yield assets;
      return;
    }
    yield null;
    yield* _backdrop(assets);
  }

  /// Light tier: draws the still layers once at [SkyGeometry.stillTime] (as the still frame shows them)
  /// into a [SkyBackdrop] (one piece each), frees the images they came from, and ends with the light
  /// assets: backdrop, clouds, birds, rain and snow.
  static Iterable<SkyAssets?> _backdrop(SkyAssets a) sync* {
    const t = SkyGeometry.stillTime;
    Paint paint() => Paint()..filterQuality = ui.FilterQuality.low;
    final sky = a.sky!, bank = a.bank!, water = a.water!;
    final backSky = _record(_w, sky.height.toDouble(), (canvas) => SkyPainter.paintBackSky(canvas, a, t, paint()));
    yield null;

    // Only the rows the front layers cover, so a frame blends no empty rows.
    final spans = [
      (bank.top, bank.top + bank.image.height),
      for (final h in a.hills) (h.top, h.top + h.image.height),
      (SkyGeometry.water, SkyGeometry.water + water.height),
      // A thick fog band is drawn a second time 50 px lower.
      for (final f in a.fog) (f.y, f.y + f.image.height + (a.fog.length > 1 ? 50 : 0)),
    ];
    final top = math.max(0.0, spans.map((s) => s.$1).reduce(math.min).floorToDouble());
    final bottom = math.min(_h, spans.map((s) => s.$2).reduce(math.max).ceilToDouble());
    final frontLand = _record(_w, bottom - top, (canvas) {
      canvas.translate(0, -top);
      SkyPainter.paintFrontLand(canvas, a, t, paint());
    });
    _free([
      sky,
      water,
      bank.image,
      for (final h in a.hills) h.image,
      for (final f in a.fog) f.image,
      ?a.sun?.image,
      ?a.moon?.image,
    ]);
    yield SkyAssets(
      scene: a.scene,
      tier: a.tier,
      sky: null,
      hills: const [],
      bank: null,
      water: null,
      clouds: a.clouds,
      fog: const [],
      sun: null,
      moon: null,
      stars: null,
      starAlpha: 0,
      rain: a.rain,
      rainSlant: a.rainSlant,
      snow: a.snow,
      birds: a.birds,
      lightning: a.lightning,
      backdrop: SkyBackdrop(backSky: backSky, frontLand: frontLand, frontTop: top),
    );
  }

  /// Frees images a bake step no longer needs (and drops them from the job's list, so a cancel does
  /// not free them twice).
  static void _free(Iterable<ui.Image> images) {
    for (final image in images.toSet()) {
      _made?.remove(image);
      image.dispose();
    }
  }

  // ---------- shared textures (made once per app run) ----------

  static ui.Image? _noise;
  static ui.Image? _birdSheet;

  /// 256 px tile of light and dark specks, drawn with srcATop over painted pixels = paper grain.
  static ui.Image get noise => _noise ??= _shared(_makeNoise);

  /// 6 birds x 2 directions (rows) by 3 wing frames (columns), 140 px cells: 420 x 1680 px.
  static ui.Image get birdSheet =>
      _birdSheet ??= _shared(() => _record(SkyBirds.sheetWidth, SkyBirds.sheetHeight, SkyBirds.paintSheet));

  /// Shared images are never part of a job's images (a cancelled job must not free them).
  static ui.Image _shared(ui.Image Function() make) {
    final job = _made;
    _made = null;
    try {
      return make();
    } finally {
      _made = job;
    }
  }

  static ui.Image _makeNoise() {
    const size = 256;
    final r = SkyRandom(7);
    final buckets = List.generate(8, (_) => <double>[]);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final n = r() - .5;
        final level = math.min(3, (n.abs() * 8).floor());
        buckets[(n < 0 ? 4 : 0) + level]
          ..add(x + .5)
          ..add(y + .5);
      }
    }
    return _record(size.toDouble(), size.toDouble(), (canvas) {
      for (var b = 0; b < 8; b++) {
        final paint = Paint()
          ..isAntiAlias = false
          ..strokeWidth = 1
          ..strokeCap = ui.StrokeCap.square
          ..color = (b < 4 ? const Color(0xFFFFFFFF) : const Color(0xFF000000)).withValues(alpha: (b % 4 + 1) * .016);
        canvas.drawRawPoints(ui.PointMode.points, Float32List.fromList(buckets[b]), paint);
      }
    });
  }

  /// Paper grain over everything already painted; [amount] follows the mock-up (7-16).
  static void _grain(Canvas canvas, double w, double h, double amount) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = ui.ImageShader(noise, ui.TileMode.repeated, ui.TileMode.repeated, _identity)
        ..blendMode = ui.BlendMode.srcATop
        ..color = Color.fromRGBO(0, 0, 0, (amount / 16).clamp(0, 1)),
    );
  }

  static final _identity = Float64List(16)
    ..[0] = 1
    ..[5] = 1
    ..[10] = 1
    ..[15] = 1;

  /// Large soft light and dark patches on painted pixels: the hand-painted unevenness.
  static void _blotches(Canvas canvas, double w, double h, SkyRandom r, int n, double alpha) {
    for (var i = 0; i < n; i++) {
      final x = r() * w, y = r() * h, radius = 80 + r() * 220;
      final colour = r() < .5 ? const Color(0xFFFFFFFF) : const Color(0xFF28242C);
      canvas.drawRect(
        Rect.fromCircle(center: Offset(x, y), radius: radius),
        Paint()
          ..blendMode = ui.BlendMode.srcATop
          ..shader = ui.Gradient.radial(Offset(x, y), radius, [
            colour.withValues(alpha: alpha),
            colour.withValues(alpha: 0),
          ]),
      );
    }
  }

  /// Images made by the bake step that is running, so a cancelled [SkyBakeJob] can free them.
  static List<ui.Image>? _made;

  /// Records [draw] and turns it into an image with `toImageSync`: the UI thread only records the
  /// drawing; the pixels are produced on the raster thread.
  static ui.Image _record(double w, double h, void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder, Rect.fromLTWH(0, 0, w, h)));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(w.ceil(), h.ceil());
    picture.dispose();
    _made?.add(image);
    return image;
  }

  // ---------- hills ----------

  /// Top edge of a hill layer: a sum of sines whose periods divide the strip width, so it wraps.
  static double Function(double) _curve(HillSpec spec, SkyRandom r) {
    final ph = [r() * _tau, r() * _tau, r() * _tau];
    final k = spec.waves;
    return (x) =>
        spec.base -
        spec.amp *
            (.62 * math.sin(_tau * k[0] * x / _sw + ph[0]) +
                .27 * math.sin(_tau * k[1] * x / _sw + ph[1]) +
                .11 * math.sin(_tau * k[2] * x / _sw + ph[2]));
  }

  /// (highest point, lowest point) of a curve.
  static (double, double) _range(double Function(double) f) {
    var lo = double.infinity, hi = double.negativeInfinity;
    for (var x = 0.0; x < _sw; x += 4) {
      final y = f(x);
      lo = math.min(lo, y);
      hi = math.max(hi, y);
    }
    return (lo, hi);
  }

  /// x of each valley, at least 200 px apart (also across the wrap).
  static List<double> _valleys(double Function(double) f) {
    final v = <double>[];
    for (var x = 0.0; x < _sw; x += 4) {
      final y = f(x);
      if (y >= f(x - 4) && y > f(x + 4)) v.add(x);
    }
    final spaced = <double>[];
    for (var i = 0; i < v.length; i++) {
      if (i == 0 || v[i] - v[i - 1] >= 200) spaced.add(v[i]);
    }
    if (spaced.length > 1 && spaced.first + _sw - spaced.last < 200) spaced.removeLast();
    return spaced;
  }

  static ui.Image _hillStrip(
    double Function(double) f,
    double top,
    double bottom,
    HillSpec spec,
    List<List<Color>> palettes,
    SkyRandom r,
    _HillLook o,
  ) {
    final h = bottom - top;
    final valleys = _valleys(f);
    final bandWidth = _sw / (4 * spec.repeats);
    final wobble = 14 * spec.scale, wavelength = 60 + r() * 40, wobblePhase = r() * 6;
    double edge(int j, double y) => j * bandWidth + spec.slope * y + wobble * math.sin(y / wavelength + wobblePhase);
    void curve(Path p, double a, double b, [double dy = 0]) {
      for (var x = a; x <= b + .1; x += 4) {
        p.lineTo(x, f(x) - top + dy);
      }
    }

    return _record(_sw, h, (canvas) {
      _decorate(canvas, f, top, spec, r, o);
      for (var i = 0; i < valleys.length; i++) {
        final xa = valleys[i], xb = i + 1 < valleys.length ? valleys[i + 1] : valleys[0] + _sw;
        final palette = palettes[i % palettes.length];
        var peak = double.infinity;
        for (var x = xa; x <= xb; x += 4) {
          peak = math.min(peak, f(x) - top);
        }
        for (final shift in const [0.0, -_sw]) {
          if (xb + shift < 0 || xa + shift > _sw) continue;
          canvas
            ..save()
            ..translate(shift, 0);
          final outline = Path()..moveTo(xa, h);
          curve(outline, xa, xb);
          outline
            ..lineTo(xb, h)
            ..close();
          canvas.clipPath(outline);
          final lo = math.min(0, spec.slope * h) - wobble, hi = math.max(0, spec.slope * h) + wobble;
          for (var j = ((xa - hi) / bandWidth).floor() - 1; j <= ((xb - lo) / bandWidth).ceil() + 1; j++) {
            final band = Path()..moveTo(edge(j, 0), 0);
            for (var y = 12.0; y <= h + 12; y += 12) {
              band.lineTo(edge(j, y), y);
            }
            for (var y = (h / 12).ceil() * 12.0 + 12; y >= 0; y -= 12) {
              band.lineTo(edge(j + 1, y) + .6, y);
            }
            canvas.drawPath(band, Paint()..color = palette[j % 4]);
          }
          final shadeEnd = math.min(h, peak + 300 * spec.scale + 60);
          canvas
            ..drawRect(
              Rect.fromLTWH(xa - 2, 0, xb - xa + 4, h),
              Paint()
                ..shader = ui.Gradient.linear(Offset(0, peak), Offset(0, math.max(peak + 1, shadeEnd)), [
                  o.shade.withValues(alpha: 0),
                  o.shade.withValues(alpha: o.shadeAlpha),
                ]),
            )
            ..restore();
        }
      }
      if (o.cap > 0) {
        // Snow caps with a wavy lower edge (periodic, so still seamless).
        double depth(double x) =>
            o.cap * (.75 + .3 * math.sin(_tau * 13 * x / _sw) + .15 * math.sin(_tau * 31 * x / _sw));
        void band(double dy, Color colour) {
          final p = Path()..moveTo(-4, f(-4) - top);
          curve(p, -4, _sw + 4);
          for (var x = _sw + 4; x >= -4; x -= 4) {
            p.lineTo(x, f(x) - top + depth(x) + dy);
          }
          canvas.drawPath(p..close(), Paint()..color = colour);
        }

        band(4, o.capShade);
        band(0, o.capColour);
      }
      _blotches(canvas, _sw, h, r, 26, .045);
      _grain(canvas, _sw, h, o.grain);
      final line = Path()..moveTo(-4, f(-4) - top);
      curve(line, -4, _sw + 4);
      canvas.drawPath(
        line,
        Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = spec.outline
          ..strokeJoin = ui.StrokeJoin.round
          ..color = o.line,
      );
    });
  }

  /// Bushes and lollipop trees on flat-enough hilltops, drawn before the hill so its edge overlaps
  /// their feet.
  static void _decorate(Canvas canvas, double Function(double) f, double top, HillSpec spec, SkyRandom r, _HillLook o) {
    final sc = spec.scale;
    final stroke = Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, 2.4 * sc)
      ..color = o.line;
    final fill = Paint();
    final items = <_Deco>[];
    for (var x = r() * 120; x < _sw; x += (90 + r() * 260) / spec.deco) {
      final dy = (f(x + 6) - f(x - 6)) / 12;
      if (dy.abs() > .55 || r() < .25) continue;
      items.add(
        _Deco(
          x: x,
          tree: r() < .35,
          n: 2 + (r() * 3).floor(),
          radii: [for (var i = 0; i < 4; i++) (11 + r() * 24) * sc],
          dx: [for (var i = 0; i < 4; i++) (r() - .5) * 30 * sc],
          height: (24 + r() * 34) * sc,
        ),
      );
    }
    // A filled, outlined circle with a small light spot up and to the left.
    void blob(
      Offset c,
      double radius,
      Color colour, {
      required double spot,
      required double lift,
      required double alpha,
    }) {
      canvas
        ..drawCircle(c, radius, fill..color = colour)
        ..drawCircle(c, radius, stroke)
        ..drawCircle(
          c.translate(-radius * .3, -radius * lift),
          radius * spot,
          fill..color = const Color(0xFFFFFFFF).withValues(alpha: alpha),
        );
    }

    // Fog hides the far hills' decoration; the items are still rolled so the random sequence (and the
    // hill's bands) stay the same with and without it.
    if (!o.deco) return;
    for (final it in items) {
      for (final sh in const [-_sw, 0.0, _sw]) {
        final x0 = it.x + sh;
        if (x0 < -120 || x0 > _sw + 120) continue;
        if (it.tree) {
          final yb = f(it.x) - top + 8, cr = it.radii[0] * .75;
          final stem = RRect.fromRectAndRadius(
            Rect.fromLTWH(x0 - 2.5 * sc - 1, yb - it.height, 5 * sc + 2, it.height + 6),
            const Radius.circular(3),
          );
          canvas
            ..drawRRect(stem, fill..color = o.mushStem)
            ..drawRRect(stem, stroke);
          blob(Offset(x0, yb - it.height), cr, o.mush, spot: .35, lift: .3, alpha: .25);
        } else {
          for (var i = 0; i < it.n; i++) {
            final radius = it.radii[i];
            final x = x0 + it.dx[i] + (i - (it.n - 1) / 2) * radius * 1.1;
            blob(Offset(x, f(x - sh) - top + radius * .3), radius, o.bush, spot: .42, lift: .35, alpha: .18);
          }
        }
      }
    }
  }

  // ---------- other sprites ----------

  /// A flat cloud: one rounded bar plus 3-5 round bumps, lit on top and shaded underneath, softened.
  static ui.Image _cloud(double w, double h, SkyRandom r, Color lit, Color under) {
    final base = h - 5, r0 = h * .24, n = 3 + (r() * 3).floor();
    final bumps = <(Offset, double)>[];
    for (var i = 0; i < n; i++) {
      final cx = w * (.2 + .6 * i / (n - 1)) + (r() - .5) * w * .06;
      final k = 1 - (cx / w - .5).abs() * 1.1;
      final radius = math.min(h * (.26 + .22 * r()) * (.55 + .6 * k), w * .2);
      bumps.add((Offset(cx, math.max(radius + 4, base - r0 - radius * .3)), radius));
    }
    return _record(w, h, (canvas) {
      canvas.saveLayer(null, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 1.6, sigmaY: 1.6));
      final paint = Paint()..color = lit;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * .05, base - 2 * r0, w * .9, 2 * r0), Radius.circular(r0)),
        paint,
      );
      for (final (c, radius) in bumps) {
        canvas.drawCircle(c, radius, paint);
      }
      canvas
        ..drawRect(
          Rect.fromLTWH(0, base - r0 * 1.05, w, h),
          Paint()
            ..color = under
            ..blendMode = ui.BlendMode.srcATop,
        )
        ..restore();
      _grain(canvas, w, h, 10);
    });
  }

  /// The soft cloud bank along the horizon, a seamless strip.
  static ui.Image _bank(Color colour, SkyRandom r) {
    const h = 240.0;
    final puffs = <(double, double, double)>[];
    for (var x = 0.0; x < _sw; x += 50 + r() * 70) {
      puffs.add((x, 140 + r() * 30, 44 + r() * 66));
    }
    return _record(_sw, h, (canvas) {
      canvas.saveLayer(null, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5));
      final paint = Paint()..color = colour;
      for (final (x, y, radius) in puffs) {
        for (final sh in const [-_sw, 0.0, _sw]) {
          canvas.drawCircle(Offset(x + sh, y), radius, paint);
        }
      }
      canvas
        ..drawRect(const Rect.fromLTWH(-20, 175, _sw + 40, h - 175 + 20), paint)
        ..restore();
      _grain(canvas, _sw, h, 9);
    });
  }

  /// The sea strip between the near islands; only 70 px, the near hills cover the rest.
  static ui.Image _water(Color colour, SkyRandom r) {
    const h = SkyGeometry.waterHeight;
    final dashes = [for (var i = 0; i < 26; i++) Rect.fromLTWH(r() * _w, 10 + r() * 34, 30 + r() * 90, 3)];
    return _record(_w, h, (canvas) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, _w, h),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, h),
            [mix(colour, const Color(0xFFFFFFFF), .18), colour, mix(colour, const Color(0xFF0B0D10), .5)],
            const [0, .25, 1],
          ),
      );
      canvas.drawRect(const Rect.fromLTWH(0, 0, _w, 3), Paint()..color = const Color(0x8CFFFFFF));
      final dash = Paint()..color = const Color(0x2EFFFFFF);
      for (final d in dashes) {
        canvas.drawRRect(RRect.fromRectAndRadius(d, const Radius.circular(2)), dash);
      }
      _grain(canvas, _w, h, 8);
    });
  }

  /// A flat disc with faint rings. With [moonPhase] it is the moon: a few craters, and the unlit part
  /// shaded in the sky's [shadow] colour (lit on the right while waxing).
  static ui.Image _disc(
    double radius,
    Color colour,
    Color ringColour,
    List<(double, double)> rings, {
    double? moonPhase,
    bool southern = false,
    Color? shadow,
  }) {
    final half = (radius * 2.7).ceilToDouble();
    final c = Offset(half, half);
    return _record(half * 2, half * 2, (canvas) {
      for (final (k, a) in rings) {
        canvas.drawCircle(c, radius * k, Paint()..color = ringColour.withValues(alpha: a));
      }
      canvas.drawCircle(c, radius, Paint()..color = colour);
      if (moonPhase == null) return;
      final crater = Paint()..color = const Color(0xFFE2DBBD);
      for (final (x, y, cr) in const [(-14.0, -10.0, 11.0), (16.0, 8.0, 8.0), (-2.0, 20.0, 6.0), (10.0, -22.0, 5.0)]) {
        canvas.drawCircle(c.translate(x, y), cr, crater);
      }
      final dark = moonShadow(radius, moonPhase, southern: southern);
      if (dark != null) {
        canvas.drawPath(dark.shift(c), Paint()..color = (shadow ?? const Color(0xFF0E1A47)).withValues(alpha: .85));
      }
    });
  }

  /// The unlit part of a moon of [radius] centred on (0, 0) at [phase] (0 new, .5 full), or null at full
  /// moon. Waxing: dark from the left limb to the terminator; waning: from the terminator to the right.
  /// [southern]: mirrored left to right, as the moon is seen south of the equator.
  static Path? moonShadow(double radius, double phase, {bool southern = false}) {
    final c = math.cos(_tau * phase);
    if (c <= -.999) return null;
    final waxing = phase < .5;
    final flip = southern ? -1.0 : 1.0;
    final path = Path();
    const steps = 24;
    for (var i = 0; i <= steps; i++) {
      final y = -radius + 2 * radius * i / steps;
      final w = math.sqrt(math.max(0, radius * radius - y * y));
      final x = (waxing ? -w : w) * flip; // the limb on the dark side
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    for (var i = steps; i >= 0; i--) {
      final y = -radius + 2 * radius * i / steps;
      final w = math.sqrt(math.max(0, radius * radius - y * y));
      path.lineTo((waxing ? c * w : -c * w) * flip, y);
    }
    return path..close();
  }

  /// Flat fog bands, softened.
  static ui.Image _fog(Color colour) {
    return _record(2200, 200, (canvas) {
      canvas.saveLayer(null, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6));
      final paint = Paint()..color = colour.withValues(alpha: .55);
      for (final (x, y, l, t) in const [
        (60.0, 30.0, 1500.0, 46.0),
        (420.0, 92.0, 1400.0, 40.0),
        (200.0, 150.0, 1700.0, 36.0),
      ]) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, l, t), Radius.circular(t / 2)), paint);
      }
      canvas.restore();
    });
  }

  /// Sky gradient (with the shade's faint top darkening baked in), painted blotches, vignette, grain.
  static ui.Image _sky(List<Color> stops, double bottom, bool night, SkyRandom r) {
    return _record(_w, bottom, (canvas) {
      final area = Rect.fromLTWH(0, 0, _w, bottom);
      canvas.drawRect(
        area,
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, bottom), stops, const [0, .32, .66, 1]),
      );
      _blotches(canvas, _w, bottom, r, 22, night ? .025 : .05);
      final centre = Offset(_w / 2, bottom * .75);
      canvas
        ..drawRect(
          area,
          Paint()
            ..shader = ui.Gradient.radial(
              centre,
              1300,
              [const Color(0x0014141E), Color.fromRGBO(20, 20, 30, night ? .25 : .2)],
              const [300 / 1300, 1],
            ),
        )
        ..drawRect(
          area,
          Paint()
            ..shader = ui.Gradient.linear(Offset.zero, Offset(0, bottom), const [Color(0x14000000), Color(0x0B000000)]),
        );
      _grain(canvas, _w, bottom, night ? 7 : 12);
    });
  }
}

class _HillLook {
  const _HillLook({
    required this.deco,
    required this.bush,
    required this.mush,
    required this.mushStem,
    required this.line,
    required this.shade,
    required this.shadeAlpha,
    required this.grain,
    required this.cap,
    required this.capColour,
    required this.capShade,
  });

  final bool deco;
  final Color bush;
  final Color mush;
  final Color mushStem;
  final Color line;
  final Color shade;
  final double shadeAlpha;
  final double grain;
  final double cap;
  final Color capColour;
  final Color capShade;
}

class _Deco {
  const _Deco({
    required this.x,
    required this.tree,
    required this.n,
    required this.radii,
    required this.dx,
    required this.height,
  });

  final double x;
  final bool tree;
  final int n;
  final List<double> radii;
  final List<double> dx;
  final double height;
}

/// One scene's bake, a piece at a time: [step] does the next piece (sky, each hill strip, bank and sea,
/// clouds, the rest; light tier also the back sky and the front land) and returns true when [result]
/// is ready. [cancel] frees whatever was made.
class SkyBakeJob {
  SkyBakeJob(this.scene, this.tier) : _pieces = SkyBaker._steps(scene, tier).iterator;

  final SkyScene scene;
  final SkyTier tier;
  final Iterator<SkyAssets?> _pieces;
  final _made = <ui.Image>[];
  SkyAssets? result;
  bool _cancelled = false;

  bool get done => result != null;

  bool step() {
    if (done || _cancelled) return true;
    SkyBaker._made = _made;
    try {
      if (_pieces.moveNext() && _pieces.current != null) result = _pieces.current;
    } finally {
      SkyBaker._made = null;
    }
    return done;
  }

  void cancel() {
    if (done || _cancelled) return;
    _cancelled = true;
    final seen = <ui.Image>{};
    for (final image in _made) {
      if (seen.add(image)) image.dispose();
    }
  }
}
