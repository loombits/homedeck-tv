import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../../domain/sky_scene.dart';
import '../../../domain/weather_reading.dart';
import '../sky/sky_assets.dart';
import '../sky/sky_motion.dart';
import '../sky/sky_specs.dart';
import 'christmas_specs.dart';

/// Pictures Christmas Wonderland uses in every scene: the birds, deer and Santa (made with Google Gemini,
/// with their shadows), and small sprites drawn once in code (a soft dot, a snow glint, a smoke puff,
/// the northern lights and the sun rays). Loaded once per app run and kept: about 6 MB of image memory.
class ChristmasSprites {
  ChristmasSprites({
    required this.birds,
    required this.deer,
    required this.santa,
    required this.dot,
    required this.glint,
    required this.puff,
    required this.aurora,
    required this.rays,
  });

  final ui.Image birds;

  /// Per deer name: (head up, grazing).
  final Map<String, (ui.Image, ui.Image)> deer;

  /// The whole team in one picture, [ChristmasLook.santaPad] px of shadow around it.
  final ui.Image santa;
  final ui.Image dot;
  final ui.Image glint;
  final ui.Image puff;
  final ui.Image aurora;
  final ui.Image rays;

  /// Sprite sizes in px.
  static const dotSize = 64.0;
  static const auroraPad = 60.0;

  static Future<ChristmasSprites>? _loading;

  /// Loads the pictures (once; later calls share the same future). Tests replace [loader].
  static Future<ChristmasSprites> load() => _loading ??= loader().catchError((Object e) {
    _loading = null;
    throw e;
  });

  static Future<ChristmasSprites> Function() loader = _loadFromBundle;

  /// Forgets the loaded sprites (tests).
  static void reset() => _loading = null;

  static Future<ChristmasSprites> _loadFromBundle() async {
    final birds = await decodeAsset('birds.png');
    final deer = <String, (ui.Image, ui.Image)>{};
    for (final d in ChristmasLook.deer) {
      deer[d.name] = (await decodeAsset('deer_${d.name}_0.png'), await decodeAsset('deer_${d.name}_1.png'));
    }
    final santa = await decodeAsset('santa_team.png');
    return ChristmasSprites(
      birds: birds,
      deer: deer,
      santa: santa,
      dot: makeDot(),
      glint: makeGlint(),
      puff: makeDot(edge: .8),
      aurora: makeAurora(),
      rays: makeRays(),
    );
  }

  /// One picture from `assets/christmas`, decoded off the UI thread.
  static Future<ui.Image> decodeAsset(String name) async {
    final data = await rootBundle.load('${ChristmasLook.assetDir}/$name');
    final buffer = await ui.ImmutableBuffer.fromUint8List(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final codec = await (await ui.ImageDescriptor.encoded(buffer)).instantiateCodec();
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  static ui.Image record(double w, double h, void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder, Rect.fromLTWH(0, 0, w, h)));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(w.ceil(), h.ceil());
    picture.dispose();
    return image;
  }

  /// A white dot fading out to the edge of its [dotSize] box ([edge]: alpha at the centre).
  static ui.Image makeDot({double edge = 1}) => record(dotSize, dotSize, (canvas) {
    const c = Offset(dotSize / 2, dotSize / 2);
    canvas.drawCircle(
      c,
      dotSize / 2,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          dotSize / 2,
          [Color.fromRGBO(255, 255, 255, edge), Color.fromRGBO(255, 255, 255, edge * .45), const Color(0x00FFFFFF)],
          const [0, .45, 1],
        ),
    );
  });

  /// A four-point snow glint: a bright centre and two thin rays that fade to their ends.
  static ui.Image makeGlint() => record(dotSize, dotSize, (canvas) {
    const c = Offset(dotSize / 2, dotSize / 2);
    canvas.drawCircle(
      c,
      dotSize * .22,
      Paint()..shader = ui.Gradient.radial(c, dotSize * .22, const [Color(0xFFFFFFFF), Color(0x00FFFFFF)]),
    );
    for (final vertical in [false, true]) {
      final a = vertical ? const Offset(dotSize / 2, 0) : const Offset(0, dotSize / 2);
      final b = vertical ? const Offset(dotSize / 2, dotSize) : const Offset(dotSize, dotSize / 2);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..strokeWidth = dotSize * .06
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(
            a,
            b,
            const [Color(0x00FFFFFF), Color(0xF2FFFFFF), Color(0x00FFFFFF)],
            const [0, .5, 1],
          ),
      );
    }
  });

  /// The northern lights: three soft green, blue and violet glows, blurred, 1300 x 260 px plus
  /// [auroraPad] around them.
  static ui.Image makeAurora() {
    const w = 1300.0, h = 260.0, p = auroraPad;
    return record(w + 2 * p, h + 2 * p, (canvas) {
      canvas
        ..saveLayer(null, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18))
        ..translate(p, p);
      for (final (cx, cy, rx, ry, colour, alpha) in const [
        (.35, .55, 520.0, 70.0, Color(0xFF5AFFAA), .55),
        (.62, .40, 420.0, 60.0, Color(0xFF78E6FF), .45),
        (.80, .60, 380.0, 80.0, Color(0xFFAA78FF), .45),
      ]) {
        canvas
          ..save()
          ..translate(w * cx, h * cy)
          ..scale(1, ry / rx)
          ..drawCircle(
            Offset.zero,
            rx * .7,
            Paint()
              ..shader = ui.Gradient.radial(Offset.zero, rx * .7, [
                colour.withValues(alpha: alpha),
                colour.withValues(alpha: 0),
              ]),
          )
          ..restore();
      }
      canvas.restore();
    });
  }

  /// A wheel of 24 thin warm rays, 720 px across, fading out from the middle.
  static ui.Image makeRays() {
    const size = 720.0, r = size / 2;
    return record(size, size, (canvas) {
      const c = Offset(r, r);
      canvas.saveLayer(null, Paint());
      final paint = Paint()..color = const Color(0xE6FFF4C8);
      for (var k = 0; k < 24; k++) {
        final a0 = k * 15 * math.pi / 180, a1 = a0 + 4 * math.pi / 180;
        canvas.drawPath(
          Path()
            ..moveTo(r, r)
            ..lineTo(r + r * math.cos(a0), r + r * math.sin(a0))
            ..lineTo(r + r * math.cos(a1), r + r * math.sin(a1))
            ..close(),
          paint,
        );
      }
      canvas
        ..drawRect(
          const Rect.fromLTWH(0, 0, size, size),
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = ui.Gradient.radial(
              c,
              r,
              const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
              const [0, .12, .68],
            ),
        )
        ..restore();
    });
  }
}

/// One cloud sprite drifting across the sky. [image] includes [pad] px of shadow around the cloud.
class ChristmasCloud {
  ChristmasCloud(
    this.image, {
    required this.start,
    required this.y,
    required this.speed,
    required this.alpha,
    required this.phase,
    required this.width,
    required this.dy,
  });

  final ui.Image image;
  final double start;
  final double y;
  final double speed;
  final double alpha;
  final double phase;

  /// The cloud's own width (without its shadow margin), for the wrap.
  final double width;

  /// From the picture's top to the cloud's own top (puffs may rise above it).
  final double dy;
}

/// A twinkling light: centre, size (px), loop period, offset and colour.
class ChristmasLight {
  const ChristmasLight(this.x, this.y, this.size, this.period, this.offset, this.colour);

  final double x;
  final double y;
  final double size;
  final double period;
  final double offset;
  final Color colour;
}

/// Everything one scene draws besides the shared [ChristmasSprites]: the picture (or, on the light
/// tier, the picture with its colour layers baked in), clouds, fog, lights and particles. Made by
/// [load]; [dispose] frees its images.
class ChristmasAssets {
  ChristmasAssets({
    required this.scene,
    required this.tier,
    required this.picture,
    required this.frame,
    required this.baked,
    required this.clouds,
    required this.fog,
    required this.fogThick,
    required this.treeLights,
    required this.stars,
    required this.glints,
    required this.dust,
    required this.birds,
    required this.rain,
    required this.rainSlant,
    required this.snow,
  });

  final SkyScene scene;
  final SkyTier tier;

  /// The day or night village (1920 x 1080).
  final ui.Image picture;

  /// The picture's frame (holly, pine, berries, lanterns, the gold arch) cut out over a see-through
  /// background, 1920 x [frameHeight], with the golden glow and storm darkening baked in. Drawn over the
  /// clouds, so they pass behind the frame.
  final ui.Image? frame;

  static const frameHeight = 620.0;

  /// True on the light tier: [picture] already has the golden glow, grey veil and darkening baked in.
  final bool baked;

  /// Cloud layers back to front (light tier: the nearest only).
  final List<List<ChristmasCloud>> clouds;
  final List<SkySprite> fog;
  final bool fogThick;
  final List<ChristmasLight> treeLights;
  final List<ChristmasLight> stars;
  final List<ChristmasLight> glints;
  final List<ChristmasLight> dust;
  final List<BirdSlot> birds;

  /// Rain, far and near layers: x, y, speed, length.
  final List<SkyParticles>? rain;
  final double rainSlant;

  /// Snow flakes in 3 size groups: x, y, speed, sway, sway speed, phase, radius.
  final List<SkyParticles>? snow;

  bool _disposed = false;

  int get cloudCount => clouds.fold(0, (n, layer) => n + layer.length);

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final seen = <ui.Image>{};
    for (final image in [
      picture,
      ?frame,
      for (final layer in clouds)
        for (final c in layer) c.image,
      for (final f in fog) f.image,
    ]) {
      if (seen.add(image)) image.dispose();
    }
  }

  /// Decodes the day or night picture (off the UI thread) and draws the scene's clouds and fog.
  static Future<ChristmasAssets> load(SkyScene scene, SkyTier tier) async {
    final picture = await pictureLoader(scene.isNight ? 'night.jpg' : 'day.jpg');
    ui.Image? frame;
    try {
      frame = await pictureLoader(scene.isNight ? 'frame_night.png' : 'frame_day.png');
    } catch (e) {
      // Without the frame the clouds simply pass in front of the holly, as in 1.5.0.
      debugPrint('HomeDeck christmas: no frame picture: $e');
    }
    return build(scene, tier, picture, frame: frame);
  }

  /// Loads a village picture; tests replace it.
  static Future<ui.Image> Function(String name) pictureLoader = ChristmasSprites.decodeAsset;

  static const _w = SkyGeometry.width, _h = SkyGeometry.height;

  /// Lays out the scene around [picture] and its [frame] (which it then owns).
  static ChristmasAssets build(SkyScene scene, SkyTier tier, ui.Image picture, {ui.Image? frame}) {
    final c = SkyConditionSpec.of(scene.kind);
    final night = scene.isNight;
    final light = tier == SkyTier.light;
    final r = SkyRandom(SkyRandom.seedOf('christmas/${scene.kind.name}/${scene.time.name}'));

    var shown = picture;
    if (light) {
      shown = ChristmasSprites.record(_w, _h, (canvas) {
        canvas.drawImage(picture, Offset.zero, Paint());
        paintColourLayers(canvas, scene);
      });
      picture.dispose();
    }
    // The frame keeps its own colours (festive on grey days too), but takes the golden glow and the
    // storm's darkening like the rest of the picture.
    ui.Image? shownFrame;
    if (frame != null) {
      final golden = ChristmasLook.golden(scene), dark = c.dark * ChristmasLook.darkStrength;
      if (golden || dark > 0) {
        shownFrame = ChristmasSprites.record(_w, frameHeight, (canvas) {
          canvas.drawImage(frame, Offset.zero, Paint());
          if (golden) {
            canvas.drawRect(
              const Rect.fromLTWH(0, 0, _w, frameHeight),
              Paint()
                ..blendMode = BlendMode.srcATop
                ..shader = _goldenShader(),
            );
          }
          if (dark > 0) {
            canvas.drawRect(
              const Rect.fromLTWH(0, 0, _w, frameHeight),
              Paint()
                ..blendMode = BlendMode.srcATop
                ..color = Color.fromRGBO(10, 12, 18, dark),
            );
          }
        });
        frame.dispose();
      } else {
        shownFrame = frame;
      }
    }

    // Clouds: three paper-cut shapes per layer, reused across the layer's clouds (as the original sky).
    final colours = ChristmasLook.cloudColours(scene.kind, night);
    final layers = ChristmasLook.cloudLayers(scene.kind);
    final first = light ? math.max(0, layers.length - 1) : 0;
    final clouds = <List<ChristmasCloud>>[];
    for (var li = first; li < layers.length; li++) {
      final l = layers[li];
      final shapes = [
        for (var k = 0; k < 3; k++)
          paperCloud(
            (l.w * (.85 + .3 * r())).roundToDouble(),
            (l.h * (.85 + .3 * r())).roundToDouble(),
            SkyRandom(97 + li * 13 + k * 7),
            colours,
            night: night,
          ),
      ];
      clouds.add([
        for (var k = 0; k < l.count; k++)
          ChristmasCloud(
            shapes[k % 3].$1,
            width: shapes[k % 3].$2,
            dy: shapes[k % 3].$3,
            start: r() * (_w + l.w),
            y: l.y0 + r() * (l.y1 - l.y0) - l.h / 2,
            speed: l.speed * (.8 + .4 * r()),
            alpha: l.alpha,
            phase: r() * 6,
          ),
      ]);
    }

    final fog = <SkySprite>[];
    final foggy = scene.kind == WeatherKind.fog;
    if (foggy || c.mist) {
      final band = fogBand(night ? const Color(0xFF3A4358) : const Color(0xFFDFE3E8));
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

    final lr = SkyRandom(SkyRandom.seedOf('christmas/lights'));
    final treeLights = [
      for (final (i, (x, y)) in ChristmasLook.treeLights.indexed)
        ChristmasLight(x, y, 16, 1.2 + lr() * 1.8, lr() * 3, ChristmasLook.bulbs[i % ChristmasLook.bulbs.length]),
    ];
    final dust = [
      for (var k = 0; k < 22; k++)
        ChristmasLight(
          850 + lr() * 230,
          470 + lr() * 220,
          2 + lr() * 3,
          6 + lr() * 5,
          lr() * 10,
          const Color(0xFFFFE28C),
        ),
    ];
    final glints = <ChristmasLight>[];
    if (ChristmasLook.glintsFor(scene)) {
      final gr = SkyRandom(SkyRandom.seedOf('christmas/glints'));
      for (var k = 0; k < 26; k++) {
        final x = 90 + gr() * 1740, y = 545 + gr() * 140, period = 3 + gr() * 5, offset = gr() * 8;
        if (x > 840 && x < 1080 && y < 690) continue;
        glints.add(ChristmasLight(x, y, 14, period, offset, const Color(0xFFFFFFFF)));
      }
    }
    final stars = <ChristmasLight>[];
    if (night && c.stars > 0) {
      final sr = SkyRandom(SkyRandom.seedOf('christmas/stars'));
      final n = (22 * c.stars).round();
      while (stars.length < n) {
        final x = 340 + sr() * 1220, y = 60 + sr() * 230, size = 4 + sr() * 5, period = 2 + sr() * 3, offset = sr() * 4;
        if ((Offset(x, y) - ChristmasLook.moon).distance < 90) continue;
        stars.add(ChristmasLight(x, y, size, period, offset, const Color(0xFFFFF8DC)));
      }
    }

    final birds = [for (var k = 0; k < ChristmasLook.birdsFor(scene); k++) BirdSlot.random(k, r)];

    final half = light ? .5 : 1.0;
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
      final groups = [<List<double>>[], <List<double>>[], <List<double>>[]];
      for (var k = 0; k < (c.snow * half).round(); k++) {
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

    return ChristmasAssets(
      scene: scene,
      tier: tier,
      picture: shown,
      frame: shownFrame,
      baked: light,
      clouds: clouds,
      fog: fog,
      fogThick: fog.length > 1,
      treeLights: treeLights,
      stars: stars,
      glints: glints,
      dust: dust,
      birds: birds,
      rain: rain,
      rainSlant: rainSpec?.slant ?? 0,
      snow: snow,
    );
  }

  static ui.Gradient _goldenShader() => ui.Gradient.linear(
    Offset.zero,
    const Offset(0, _h),
    const [
      Color.fromRGBO(255, 120, 80, .42),
      Color.fromRGBO(255, 160, 110, .28),
      Color.fromRGBO(140, 70, 110, .16),
      Color.fromRGBO(0, 0, 0, 0),
    ],
    const [0, .38, .62, .85],
  );

  /// The colour layers over the picture: the warm glow at sunrise and sunset, a light grey veil on a
  /// cloudy sky (the original sky's grey colours at [ChristmasLook.veilStrength] of its strength, so the
  /// reds and greens stay strong), a soft darkening in rain and storms and the light lift of snow. Full
  /// screen, in design px.
  static void paintColourLayers(Canvas canvas, SkyScene scene) {
    const area = Rect.fromLTWH(0, 0, _w, _h);
    final c = SkyConditionSpec.of(scene.kind);
    if (ChristmasLook.golden(scene)) canvas.drawRect(area, Paint()..shader = _goldenShader());
    final grey = c.grey * ChristmasLook.veilStrength;
    if (grey > 0) {
      final spec = SkyTimeSpec.of(scene.time);
      final g0 = spec.grey.first, g1 = spec.grey.last;
      canvas.drawRect(
        area,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, _h),
            [
              g0.withValues(alpha: grey * .8),
              g1.withValues(alpha: grey * .62),
              g1.withValues(alpha: grey * .3),
              g1.withValues(alpha: 0),
            ],
            const [0, .34, .48, .62],
          ),
      );
    }
    final dark = c.dark * ChristmasLook.darkStrength;
    if (dark > 0) {
      canvas.drawRect(area, Paint()..color = Color.fromRGBO(10, 12, 18, dark));
    } else if (c.snowy) {
      canvas.drawRect(area, Paint()..color = const Color.fromRGBO(221, 228, 239, .12));
    }
  }

  /// Shadow margin around a cloud picture.
  static const cloudPad = 16.0;

  /// A paper-cut cloud about [w] x [h]: a flat-bottomed strip with round puffs sitting on it (more puffs
  /// on wider clouds, biggest in the middle), a second, darker sheet peeking out behind, a scalloped
  /// underside, a thin cut shadow and a soft drop shadow. Returns the picture, the cloud's width and how
  /// far the cloud's top is below the picture's top; the picture starts [cloudPad] px left of the cloud.
  static (ui.Image, double, double) paperCloud(
    double w,
    double h,
    SkyRandom rs,
    List<Color> colours, {
    required bool night,
  }) {
    final base = h - 5, r0 = h * .16;
    Path blob(double x0, double x1, double bs, double hs) {
      final path = Path()..addRRect(RRect.fromLTRBR(x0, bs - 2 * r0, x1, bs, Radius.circular(r0)));
      final span = x1 - x0, n = math.max(3, (span / (hs * .95)).round());
      for (var q = 0; q < n; q++) {
        final cx = x0 + span * (.12 + .76 * q / (n - 1)) + (rs() - .5) * span * .04;
        final kk = 1 - ((cx - x0) / span - .5).abs() * 1.3;
        final rad = math.min(hs * (.36 + .18 * rs()) * (.62 + .55 * kk), span * .22);
        path.addOval(Rect.fromCircle(center: Offset(cx, bs - rad), radius: rad));
      }
      return path;
    }

    final front = blob(w * .04, w * .96, base, h);
    final back = blob(w * .18, w * .99, base - h * .12, h * .92);
    final uy = base - r0 * 1.3, ur = math.max(12.0, h * .12);
    final under = Path()..addRect(Rect.fromLTWH(0, uy, w, h - uy));
    for (var x = ur * (.5 + rs()); x < w; x += ur * (1.8 + .6 * rs())) {
      under.addOval(Rect.fromCircle(center: Offset(x, uy), radius: ur));
    }
    final top = math.min(front.getBounds().top, back.getBounds().top);
    const pad = cloudPad;
    final image = ChristmasSprites.record(w + 2 * pad, h - top + 2 * pad + 8, (canvas) {
      canvas.translate(pad, pad - top);
      canvas
        ..drawPath(
          Path.combine(PathOperation.union, front, back).shift(const Offset(0, 6)),
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, night ? .35 : .16)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        )
        ..drawPath(back, Paint()..color = colours[2])
        ..drawPath(front.shift(const Offset(0, 5)), Paint()..color = const Color.fromRGBO(0, 0, 0, .16))
        ..drawPath(front, Paint()..color = colours[0])
        ..save()
        ..clipPath(front)
        ..drawPath(under, Paint()..color = colours[1])
        ..restore();
    });
    return (image, w, pad - top);
  }

  /// Fog: long soft wisps (wide ellipses that fade out at their edges), blurred, 2200 x 200 px.
  static ui.Image fogBand(Color colour) => ChristmasSprites.record(2200, 200, (canvas) {
    canvas.saveLayer(null, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8));
    for (final (x, y, rx, ry) in const [
      (550.0, 50.0, 750.0, 24.0),
      (1320.0, 110.0, 700.0, 20.0),
      (880.0, 165.0, 850.0, 18.0),
      (1650.0, 50.0, 750.0, 24.0),
      (1980.0, 165.0, 850.0, 18.0),
    ]) {
      canvas
        ..save()
        ..translate(x, y)
        ..scale(1, ry / rx)
        ..drawCircle(
          Offset.zero,
          rx,
          Paint()
            ..shader = ui.Gradient.radial(Offset.zero, rx, [
              colour.withValues(alpha: .55),
              colour.withValues(alpha: 0),
            ]),
        )
        ..restore();
    }
    canvas.restore();
  });
}
