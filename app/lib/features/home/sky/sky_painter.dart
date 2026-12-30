import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/sky_scene.dart';
import 'sky_assets.dart';
import 'sky_baker.dart';
import 'sky_motion.dart';
import 'sky_specs.dart';

/// Draws one frame of the weather sky from [assets] at [time] seconds: only drawImage / drawImageRect of
/// the baked images, batched particles (drawRawPoints) and the birds (one drawRawAtlas). Without assets
/// (not baked yet, or released in the background) it draws the plain sky gradient of [scene]. Repaints
/// when [time] changes. While [fadeFrom] is set (the previous frame) it is drawn on top and fades out
/// over [fadeSeconds] from [fadeStart].
class SkyPainter extends CustomPainter {
  SkyPainter({
    required this.assets,
    required this.scene,
    required this.time,
    this.fadeFrom,
    this.fadeStart = 0,
    this.showBirds = true,
  }) : super(repaint: time);

  static const fadeSeconds = 2.0;

  final SkyAssets? assets;
  final SkyScene scene;
  final ValueListenable<double> time;
  final ui.Image? fadeFrom;
  final double fadeStart;
  final bool showBirds;

  /// 1 → 0 with an ease (smoothstep) over the cross-fade.
  static double fadeAlpha(double elapsed) {
    final k = (elapsed / fadeSeconds).clamp(0.0, 1.0);
    return 1 - k * k * (3 - 2 * k);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final assets = this.assets;
    if (assets == null) {
      paintPlain(canvas, size, scene);
    } else {
      paintScene(canvas, size, assets, t, showBirds: showBirds);
    }
    final from = fadeFrom;
    if (from != null) {
      final a = fadeAlpha(t - fadeStart);
      if (a > 0) {
        canvas.drawImageRect(
          from,
          Rect.fromLTWH(0, 0, from.width.toDouble(), from.height.toDouble()),
          Offset.zero & size,
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, a)
            ..filterQuality = FilterQuality.low,
        );
      }
    }
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.assets != assets ||
      (assets == null && old.scene != scene) ||
      old.fadeFrom != fadeFrom ||
      old.showBirds != showBirds ||
      old.time != time;

  /// The plain sky: the scene's gradient down to the hills' level, then its lowest colour (the shade
  /// darkens the bottom). One rectangle.
  static void paintPlain(Canvas canvas, Size size, SkyScene scene) {
    final bottom = size.height * 560 / SkyGeometry.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, bottom), SkyBaker.skyStops(scene), const [0, .32, .66, 1]),
    );
  }

  /// Draws [assets] at [t] into [size] (design px scaled to fit). Also used to take the cross-fade
  /// snapshot of the outgoing scene. The light tier ([SkyAssets.backdrop]) draws the baked backdrop
  /// images in place of the sky and landscape layers.
  static void paintScene(Canvas canvas, Size size, SkyAssets assets, double t, {bool showBirds = true}) {
    canvas
      ..save()
      ..scale(size.width / SkyGeometry.width, size.height / SkyGeometry.height);
    final paint = Paint()..filterQuality = FilterQuality.low;
    final flash = assets.lightning ? SkyMotion.lightning(t) : null;
    final backdrop = assets.backdrop;
    if (backdrop == null) {
      paintBackSky(canvas, assets, t, paint);
      for (final layer in assets.clouds) {
        _clouds(canvas, layer, t, paint, flash);
      }
      paintFrontLand(canvas, assets, t, paint);
    } else {
      // Opaque, so it replaces what is under it instead of blending.
      paint.blendMode = BlendMode.src;
      canvas.drawImage(backdrop.backSky, Offset.zero, paint);
      paint.blendMode = BlendMode.srcOver;
      for (final layer in assets.clouds) {
        _clouds(canvas, layer, t, paint, flash);
      }
      paint.color = const Color(0xFF000000);
      canvas.drawImage(backdrop.frontLand, Offset(0, backdrop.frontTop), paint);
    }
    if (showBirds) _birds(canvas, assets, t);
    _rain(canvas, assets, t);
    _snow(canvas, assets, t);
    if (flash != null) {
      final (f, x) = flash;
      const reach = 700.0;
      canvas.drawRect(
        Rect.fromCircle(center: Offset(x, 160), radius: reach),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(Offset(x, 160), reach, [
            const Color(0xFFCFD8FF).withValues(alpha: .26 * f),
            const Color(0x00CFD8FF),
          ]),
      );
    }
    canvas.restore();
  }

  /// The layers behind the clouds (sky, stars, sun or moon) in design px. Also bakes the light tier's
  /// [SkyBackdrop.backSky]; needs the full set of images (not the light tier's final assets).
  static void paintBackSky(Canvas canvas, SkyAssets assets, double t, Paint paint) {
    canvas.drawImage(assets.sky!, Offset.zero, paint);
    _stars(canvas, assets, t);
    for (final disc in [?assets.sun, ?assets.moon]) {
      final half = disc.image.width / 2;
      paint.color = Color.fromRGBO(0, 0, 0, disc.alpha);
      canvas.drawImage(disc.image, Offset(disc.x - half, disc.y - half + math.sin(t * .08) * 2), paint);
    }
  }

  /// The layers in front of the clouds (bank, hills, sea, fog) in design px. Also bakes the light
  /// tier's [SkyBackdrop.frontLand].
  static void paintFrontLand(Canvas canvas, SkyAssets assets, double t, Paint paint) {
    _strip(canvas, assets.bank!, t, paint);
    _strip(canvas, assets.hills[0], t, paint);
    _strip(canvas, assets.hills[1], t, paint);
    paint.color = const Color(0xFF000000);
    canvas.drawImage(assets.water!, const Offset(0, SkyGeometry.water), paint);
    _strip(canvas, assets.hills[2], t, paint);
    _fog(canvas, assets, t, paint);
  }

  /// A seamless strip drifting left: only the visible part, in one or two pieces.
  static void _strip(Canvas canvas, SkyStrip strip, double t, Paint paint) {
    const w = SkyGeometry.width, sw = SkyGeometry.stripWidth;
    final image = strip.image;
    final h = image.height.toDouble();
    final sx = SkyMotion.wrap(strip.start + strip.speed * t, sw);
    final first = math.min(sw - sx, w);
    paint.color = Color.fromRGBO(0, 0, 0, strip.alpha);
    canvas.drawImageRect(image, Rect.fromLTWH(sx, 0, first, h), Rect.fromLTWH(0, strip.top, first, h), paint);
    if (first < w) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, w - first, h),
        Rect.fromLTWH(first, strip.top, w - first, h),
        paint,
      );
    }
  }

  static void _clouds(Canvas canvas, List<SkySprite> layer, double t, Paint paint, (double, double)? flash) {
    for (final cloud in layer) {
      final w = cloud.image.width.toDouble();
      final x = SkyMotion.wrap(cloud.start + cloud.speed * t, SkyGeometry.width + w) - w;
      final at = Offset(x, cloud.y + math.sin(t * .05 + cloud.phase) * 3);
      paint.color = Color.fromRGBO(0, 0, 0, cloud.alpha);
      canvas.drawImage(cloud.image, at, paint);
      if (flash != null) {
        // Lightning lights the clouds near it from inside; never a white screen.
        final (f, fx) = flash;
        final a = f * .3 * math.max(0, 1 - (x + w / 2 - fx).abs() / 900);
        if (a > 0) {
          canvas.drawImage(
            cloud.image,
            at,
            Paint()
              ..blendMode = BlendMode.plus
              ..color = Color.fromRGBO(0, 0, 0, a),
          );
        }
      }
    }
  }

  static void _fog(Canvas canvas, SkyAssets assets, double t, Paint paint) {
    final thick = assets.fog.length > 1;
    for (final band in assets.fog) {
      final w = band.image.width.toDouble();
      paint.color = Color.fromRGBO(0, 0, 0, band.alpha);
      final x = band.start + band.speed * t;
      canvas.drawImage(band.image, Offset(SkyMotion.wrap(x, SkyGeometry.width + w) - w, band.y), paint);
      if (thick) {
        canvas.drawImage(band.image, Offset(SkyMotion.wrap(x + 1100, SkyGeometry.width + w) - w, band.y + 50), paint);
      }
    }
  }

  // Reused buffers: positions are written in place each frame.
  static final _points = List.generate(4, (_) => Float32List(2 * 160));
  static final _sparkles = List.generate(4, (_) => Float32List(8 * 32));
  static final _lines = Float32List(4 * 240);
  static final _atlasTransforms = Float32List(4 * 8);
  static final _atlasRects = Float32List(4 * 8);

  /// Stars in 4 brightness groups (dots plus a few small crosses), each group one or two calls.
  static void _stars(Canvas canvas, SkyAssets assets, double t) {
    final stars = assets.stars;
    if (stars == null || assets.starAlpha <= 0) return;
    final dots = List.filled(4, 0), crosses = List.filled(4, 0);
    final d = stars.data;
    for (var i = 0; i < stars.count; i++) {
      final o = i * 6;
      final a = assets.starAlpha * d[o + 2] * (.62 + .38 * math.sin(t * d[o + 3] + d[o + 4]));
      final b = math.max(0, math.min(3, (a * 4).floor()));
      final x = d[o], y = d[o + 1];
      if (d[o + 5] > 0) {
        final buf = _sparkles[b];
        final k = crosses[b]++ * 8;
        if (k + 8 > buf.length) continue;
        buf
          ..[k] = x - 5
          ..[k + 1] = y
          ..[k + 2] = x + 5
          ..[k + 3] = y
          ..[k + 4] = x
          ..[k + 5] = y - 5
          ..[k + 6] = x
          ..[k + 7] = y + 5;
      } else {
        final buf = _points[b];
        final k = dots[b]++ * 2;
        if (k + 2 > buf.length) continue;
        buf
          ..[k] = x
          ..[k + 1] = y;
      }
    }
    final paint = Paint();
    for (var b = 0; b < 4; b++) {
      paint.color = Color.fromRGBO(255, 255, 255, (b + .5) / 4);
      if (dots[b] > 0) {
        paint.strokeWidth = 2;
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.sublistView(_points[b], 0, math.min(dots[b] * 2, _points[b].length)),
          paint,
        );
      }
      if (crosses[b] > 0) {
        paint.strokeWidth = 1.5;
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(_sparkles[b], 0, math.min(crosses[b] * 8, _sparkles[b].length)),
          paint,
        );
      }
    }
  }

  /// Rain: short rounded dashes at low alpha, far and near layers, one call each. Rain and snow fall
  /// only to where the hills stop; below that is the plain background behind the tiles.
  static void _rain(Canvas canvas, SkyAssets assets, double t) {
    final rain = assets.rain;
    if (rain == null) return;
    final slant = assets.rainSlant;
    final colour = assets.scene.isNight ? const Color(0xFFA9B8D8) : const Color(0xFFEEF4FB);
    for (var layer = 0; layer < rain.length; layer++) {
      final p = rain[layer];
      final n = math.min(p.count, _lines.length ~/ 4);
      final d = p.data;
      for (var i = 0; i < n; i++) {
        final o = i * 4, len = d[o + 3];
        final y = SkyMotion.wrap(d[o + 1] + d[o + 2] * t, SkyGeometry.nearBottom + len) - len;
        final x = SkyMotion.wrap(d[o] + d[o + 2] * slant * t, SkyGeometry.width);
        _lines
          ..[o] = x
          ..[o + 1] = y
          ..[o + 2] = x - len * slant
          ..[o + 3] = y - len;
      }
      final near = layer == 1;
      canvas.drawRawPoints(
        ui.PointMode.lines,
        Float32List.sublistView(_lines, 0, n * 4),
        Paint()
          ..color = colour.withValues(alpha: near ? .34 : .2)
          ..strokeWidth = near ? 3.2 : 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// Snow: flat round flakes in 3 size groups (bigger = nearer = brighter), one call each.
  static void _snow(Canvas canvas, SkyAssets assets, double t) {
    final snow = assets.snow;
    if (snow == null) return;
    final buf = _lines;
    for (var g = 0; g < snow.length; g++) {
      final p = snow[g];
      if (p.count == 0) continue;
      final n = math.min(p.count, buf.length ~/ 2);
      final d = p.data;
      for (var i = 0; i < n; i++) {
        final o = i * 7, radius = d[o + 6];
        buf[i * 2 + 1] = SkyMotion.wrap(d[o + 1] + d[o + 2] * t, SkyGeometry.nearBottom - 5) - 5;
        buf[i * 2] = SkyMotion.wrap(
          d[o] + math.sin(t * d[o + 4] + d[o + 5]) * d[o + 3] + 5 * t * (radius / 3),
          SkyGeometry.width,
        );
      }
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.sublistView(buf, 0, n * 2),
        Paint()
          ..color = Color.fromRGBO(255, 255, 255, .55 + g * .18)
          ..strokeWidth = d[6] * 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// Every visible bird in one drawRawAtlas call from the shared sprite sheet.
  static void _birds(Canvas canvas, SkyAssets assets, double t) {
    if (assets.birds.isEmpty) return;
    const cell = SkyGeometry.birdCell;
    var n = 0;
    for (final slot in assets.birds) {
      final pose = SkyMotion.bird(slot, t);
      if (pose == null || n == 8) continue;
      final scale = slot.scale / SkyGeometry.birdSheetScale;
      final scos = math.cos(pose.rotation) * scale, ssin = math.sin(pose.rotation) * scale;
      final o = n * 4;
      _atlasTransforms
        ..[o] = scos
        ..[o + 1] = ssin
        ..[o + 2] = pose.x - scos * cell / 2 + ssin * cell / 2
        ..[o + 3] = pose.y - ssin * cell / 2 - scos * cell / 2;
      final row = pose.colour * 2 + (pose.direction < 0 ? 1 : 0);
      _atlasRects
        ..[o] = pose.frame * cell
        ..[o + 1] = row * cell
        ..[o + 2] = (pose.frame + 1) * cell
        ..[o + 3] = (row + 1) * cell;
      n++;
    }
    if (n == 0) return;
    canvas.drawRawAtlas(
      SkyBaker.birdSheet,
      Float32List.sublistView(_atlasTransforms, 0, n * 4),
      Float32List.sublistView(_atlasRects, 0, n * 4),
      null,
      null,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }
}

/// The fixed shade over the sky that keeps the clock, the app name and the tiles readable: dark in the
/// top-right corner, behind the name at the left, and from the hills down to the plain background.
/// Drawn only where it is not see-through (about 0.7 screens of pixels), and never repainted.
class SkyShadePainter extends CustomPainter {
  const SkyShadePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / SkyGeometry.width, size.height / SkyGeometry.height);
    // Clock corner: ellipse 820 x 460 at the top-right, 52% black fading out by 72%.
    canvas
      ..save()
      ..translate(SkyGeometry.width, 0)
      ..scale(1, 460 / 820)
      ..drawRect(
        const Rect.fromLTWH(-820 * .72, 0, 820 * .72, 820 * .72),
        Paint()
          ..shader = ui.Gradient.radial(Offset.zero, 820, const [Color(0x85000000), Color(0x00000000)], const [0, .72]),
      )
      ..restore();
    // App name: ellipse 900 x 420 at the left edge, 640 px down, 42% black fading out by 70%.
    canvas
      ..save()
      ..translate(0, 640)
      ..scale(1, 420 / 900)
      ..drawRect(
        const Rect.fromLTWH(0, -900 * .7, 900 * .7, 900 * .7 * 2),
        Paint()
          ..shader = ui.Gradient.radial(Offset.zero, 900, const [Color(0x6B000000), Color(0x00000000)], const [0, .7]),
      )
      ..restore();
    // Tiles: background colour from 18% at 58% height to 96% at 80%, solid where the hills stop (900 px),
    // so there is no edge between the hills and the plain background below them.
    const top = SkyGeometry.height * .52, bottom = SkyGeometry.nearBottom, span = bottom - top;
    canvas
      ..drawRect(
        const Rect.fromLTRB(0, top, SkyGeometry.width, bottom),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, top),
            const Offset(0, bottom),
            const [Color(0x0A000000), Color(0x2E0B0D10), Color(0x9E0B0D10), Color(0xF50B0D10), Color(0xFF0B0D10)],
            const [0, (1080 * .58 - top) / span, (1080 * .66 - top) / span, (1080 * .80 - top) / span, 1],
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(SkyShadePainter oldDelegate) => false;
}
