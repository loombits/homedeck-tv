import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/sky_scene.dart';
import '../sky/sky_motion.dart';
import '../sky/sky_painter.dart';
import '../sky/sky_specs.dart';
import 'christmas_assets.dart';
import 'christmas_motion.dart';
import 'christmas_specs.dart';

/// Draws one frame of Christmas Wonderland at [time] seconds. Without assets (not loaded yet, or freed
/// in the background) it draws the original sky's plain gradient for [scene]. While [fadeFrom] is set
/// (the previous frame) it is drawn on top and fades out over [SkyPainter.fadeSeconds].
class ChristmasPainter extends CustomPainter {
  ChristmasPainter({
    required this.assets,
    required this.sprites,
    required this.scene,
    required this.time,
    this.fadeFrom,
    this.fadeStart = 0,
    this.fullScreen = false,
  }) : super(repaint: time);

  /// The Shield screensaver: the village fills the whole screen (no plain band below the hills' foot,
  /// rain and snow fall to the bottom edge).
  final bool fullScreen;

  final ChristmasAssets? assets;
  final ChristmasSprites? sprites;
  final SkyScene scene;
  final ValueListenable<double> time;
  final ui.Image? fadeFrom;
  final double fadeStart;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final assets = this.assets, sprites = this.sprites;
    if (assets == null || sprites == null) {
      SkyPainter.paintPlain(canvas, size, scene);
    } else {
      paintScene(canvas, size, assets, sprites, t, fullScreen: fullScreen);
    }
    final from = fadeFrom;
    if (from != null) {
      final a = SkyPainter.fadeAlpha(t - fadeStart);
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
  bool shouldRepaint(ChristmasPainter old) =>
      old.assets != assets ||
      old.sprites != sprites ||
      (assets == null && old.scene != scene) ||
      old.fadeFrom != fadeFrom ||
      old.fullScreen != fullScreen ||
      old.time != time;

  /// The whole scene at [t] into [size] (design px scaled to fit), bottom to top: the village picture
  /// with its lights, smoke, deer and magic, the colour layers, clouds, storm glow, fog, Santa (night),
  /// the picture's frame (so clouds and Santa pass behind the holly and lanterns) with the lantern glows,
  /// birds (day), rain and snow. The fixed shade is drawn by the view on top.
  static void paintScene(
    Canvas canvas,
    Size size,
    ChristmasAssets assets,
    ChristmasSprites sprites,
    double t, {
    bool fullScreen = false,
  }) {
    final scene = assets.scene;
    canvas
      ..save()
      ..scale(size.width / SkyGeometry.width, size.height / SkyGeometry.height);
    final paint = Paint()..filterQuality = FilterQuality.low;

    // The picture (held still) and what is painted on it.
    paint.blendMode = BlendMode.src;
    canvas.drawImage(assets.picture, Offset.zero, paint);
    paint.blendMode = BlendMode.srcOver;
    _magic(canvas, scene, sprites, t, paint);
    _lights(canvas, assets, sprites, t);
    _smoke(canvas, scene, sprites, t);
    _deer(canvas, sprites, t, paint);

    if (!assets.baked) ChristmasAssets.paintColourLayers(canvas, scene);
    final flash = SkyConditionSpec.of(scene.kind).lightning ? SkyMotion.lightning(t) : null;
    for (final layer in assets.clouds) {
      _clouds(canvas, layer, t, paint, flash);
    }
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
    _fog(canvas, assets, t, paint);
    // Santa flies behind the holly and lanterns, as the clouds do (1.5.3).
    if (ChristmasLook.santaFor(scene)) _santa(canvas, sprites, t);
    final frame = assets.frame;
    if (frame != null) canvas.drawImage(frame, Offset.zero, paint);
    _lanterns(canvas, assets, sprites, t);
    _birds(canvas, assets, sprites, t);
    final bottom = fullScreen ? SkyGeometry.height : SkyGeometry.nearBottom;
    _rain(canvas, assets, t, bottom);
    _snow(canvas, assets, t, bottom);
    // On Home, below the hills' foot the screen is the plain background, as with the original sky (the
    // shade reaches it there), so the picture's lower edge never shows under the grid.
    if (!fullScreen) {
      canvas.drawRect(
        const Rect.fromLTRB(0, SkyGeometry.nearBottom, SkyGeometry.width, SkyGeometry.height),
        Paint()..color = const Color(0xFF0B0D10),
      );
    }
    canvas.restore();
  }

  // ---------- sprite batches ----------

  static final _transforms = Float32List(4 * 96);
  static final _rects = Float32List(4 * 96);
  static final _colours = Int32List(96);
  static int _n = 0;

  /// Adds one sprite: [src] in its sheet, centred on ([x], [y]) at [scale] and [turn], tinted [colour].
  static void _add(Rect src, double x, double y, double scale, Color colour, {double turn = 0, Offset? anchor}) {
    if (_n == _colours.length) return;
    final a = anchor ?? src.size.center(Offset.zero);
    final scos = math.cos(turn) * scale, ssin = math.sin(turn) * scale;
    final o = _n * 4;
    _transforms
      ..[o] = scos
      ..[o + 1] = ssin
      ..[o + 2] = x - scos * a.dx + ssin * a.dy
      ..[o + 3] = y - ssin * a.dx - scos * a.dy;
    _rects
      ..[o] = src.left
      ..[o + 1] = src.top
      ..[o + 2] = src.right
      ..[o + 3] = src.bottom;
    _colours[_n] = colour.toARGB32();
    _n++;
  }

  static void _flush(Canvas canvas, ui.Image sheet, {BlendMode blend = BlendMode.srcOver, bool tint = true}) {
    if (_n == 0) return;
    canvas.drawRawAtlas(
      sheet,
      Float32List.sublistView(_transforms, 0, _n * 4),
      Float32List.sublistView(_rects, 0, _n * 4),
      tint ? Int32List.sublistView(_colours, 0, _n) : null,
      tint ? BlendMode.modulate : null,
      null,
      Paint()
        ..filterQuality = FilterQuality.low
        ..blendMode = blend,
    );
    _n = 0;
  }

  static const _dotRect = Rect.fromLTWH(0, 0, ChristmasSprites.dotSize, ChristmasSprites.dotSize);

  /// A soft dot whose glow fades out at radius [r].
  static void _glow(double x, double y, double r, Color colour) =>
      _add(_dotRect, x, y, r / (ChristmasSprites.dotSize / 2), colour);

  // ---------- the village ----------

  /// Northern lights and a shooting star (clear nights), or sun rays (clear days).
  static void _magic(Canvas canvas, SkyScene scene, ChristmasSprites sprites, double t, Paint paint) {
    if (ChristmasLook.auroraFor(scene)) {
      final (alpha, dx, stretch) = ChristmasMotion.aurora(t);
      const p = ChristmasSprites.auroraPad;
      canvas
        ..save()
        ..translate(300 + dx + 650, 40 + 130)
        ..scale(1, stretch)
        ..drawImage(
          sprites.aurora,
          const Offset(-650 - p, -130 - p),
          Paint()
            ..blendMode = BlendMode.plus
            ..color = Color.fromRGBO(0, 0, 0, alpha),
        )
        ..restore();
      final star = ChristmasMotion.shootingStar(t);
      if (star != null) {
        final (alpha, k) = star;
        // From (1500, 110) up and to the left, 160 px long, tilted 18 degrees.
        final head = Offset(1500 - 620 * k, 110 - 200 * k);
        const angle = 18 * math.pi / 180;
        final tail = head + Offset(160 * math.cos(angle), 160 * math.sin(angle));
        canvas.drawLine(
          head,
          tail,
          Paint()
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.linear(head, tail, [Color.fromRGBO(255, 255, 255, alpha), const Color(0x00FFFFFF)]),
        );
      }
    }
    if (ChristmasLook.sunFor(scene)) {
      final (x, y, r) = ChristmasLook.rays;
      final alpha = ChristmasLook.golden(scene) ? .3 : .22;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(ChristmasMotion.rays(t))
        ..drawImage(
          sprites.rays,
          Offset(-r, -r),
          Paint()
            ..blendMode = BlendMode.plus
            ..color = Color.fromRGBO(0, 0, 0, alpha),
        )
        ..restore();
    }
  }

  /// The lanterns' flickering glow (one call, added light), over the frame they hang in.
  static void _lanterns(Canvas canvas, ChristmasAssets assets, ChristmasSprites sprites, double t) {
    final night = assets.scene.isNight;
    final lantern = night ? const Color(0xFFFFBE5A) : const Color(0xFFFFC878);
    for (final (i, (x, y, r)) in ChristmasLook.lanterns.indexed) {
      final f = ChristmasMotion.flicker(t, 2.2 + i * .37, i * .5);
      _glow(x, y, r * .7, lantern.withValues(alpha: (night ? .75 : .45) * f));
    }
    _flush(canvas, sprites.dot, blend: BlendMode.plus);
  }

  /// The star on the tree and the sun's glow, tree lights, night stars and magic dust (one call, added
  /// light), then the snow glints (another). Behind the clouds.
  static void _lights(Canvas canvas, ChristmasAssets assets, ChristmasSprites sprites, double t) {
    final scene = assets.scene;
    final (sx, sy, sr) = ChristmasLook.treeStar;
    final (sa, ss) = ChristmasMotion.pulse(t, 3);
    _glow(sx, sy, sr * .65 * ss, const Color(0xFFFFEC96).withValues(alpha: .9 * sa));
    if (ChristmasLook.sunFor(scene)) {
      final (gx, gy, gr) = ChristmasLook.sunGlow;
      final (ga, gs) = ChristmasMotion.pulse(t, 6);
      _glow(gx, gy, gr * .62 * gs, const Color(0xFFFFF6C8).withValues(alpha: .7 * ga));
    }
    for (final l in assets.treeLights) {
      final (a, s) = ChristmasMotion.twinkle(t, l.period, l.offset);
      _glow(l.x, l.y, l.size * .5 * s, Color.lerp(l.colour, const Color(0xFFFFFFFF), .3)!.withValues(alpha: a));
    }
    for (final l in assets.stars) {
      final (a, s) = ChristmasMotion.twinkle(t, l.period, l.offset);
      _glow(l.x, l.y, (l.size / 2 + 3) * s, l.colour.withValues(alpha: .95 * a));
    }
    for (final l in assets.dust) {
      final (a, dx, dy) = ChristmasMotion.dust(t, l.period, l.offset);
      if (a > 0) _glow(l.x + dx, l.y + dy, l.size / 2 + 3, l.colour.withValues(alpha: .95 * a));
    }
    _flush(canvas, sprites.dot, blend: BlendMode.plus);
    for (final l in assets.glints) {
      final (a, s, turn) = ChristmasMotion.glint(t, l.period, l.offset);
      if (a > 0) {
        _add(
          _dotRect,
          l.x,
          l.y,
          s * l.size / ChristmasSprites.dotSize * 1.6,
          l.colour.withValues(alpha: a),
          turn: turn,
        );
      }
    }
    _flush(canvas, sprites.glint, blend: BlendMode.plus);
  }

  /// Three puffs from each chimney.
  static void _smoke(Canvas canvas, SkyScene scene, ChristmasSprites sprites, double t) {
    final colour = scene.isNight ? const Color(0xFFD7DEF0) : const Color(0xFFFAFAFC);
    for (final (ci, (x, y)) in ChristmasLook.chimneys.indexed) {
      for (var p = 0; p < 3; p++) {
        final (a, dx, dy, s) = ChristmasMotion.smoke(t, p * 2 + ci * .7);
        if (a > 0) _glow(x + dx, y + dy, 10 * s, colour.withValues(alpha: a));
      }
    }
    _flush(canvas, sprites.puff);
  }

  /// Each deer cross-fades between its head-up and grazing pictures.
  static void _deer(Canvas canvas, ChristmasSprites sprites, double t, Paint paint) {
    const pad = ChristmasLook.deerPad / ChristmasLook.deerScale;
    for (final d in ChristmasLook.deer) {
      final (up, down) = sprites.deer[d.name]!;
      final u = ChristmasMotion.headUp(t, d.period, d.offset);
      final scale = d.width / (up.width - 2 * ChristmasLook.deerPad);
      for (final (image, alpha) in [(up, u), (down, 1 - u)]) {
        if (alpha <= 0) continue;
        paint.color = Color.fromRGBO(0, 0, 0, alpha);
        canvas
          ..save()
          ..translate(d.left - pad, d.top - pad)
          ..scale(scale)
          ..drawImage(image, Offset.zero, paint)
          ..restore();
      }
    }
    paint.color = const Color(0xFF000000);
  }

  // ---------- the sky ----------

  static void _clouds(Canvas canvas, List<ChristmasCloud> layer, double t, Paint paint, (double, double)? flash) {
    for (final cloud in layer) {
      final w = cloud.width;
      const pad = ChristmasAssets.cloudPad;
      final x = SkyMotion.wrap(cloud.start + cloud.speed * t, SkyGeometry.width + w + 2 * pad) - w - pad;
      final at = Offset(x - pad, cloud.y - cloud.dy + math.sin(t * .05 + cloud.phase) * 3);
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
    paint.color = const Color(0xFF000000);
  }

  static void _fog(Canvas canvas, ChristmasAssets assets, double t, Paint paint) {
    for (final band in assets.fog) {
      final w = band.image.width.toDouble();
      paint.color = Color.fromRGBO(0, 0, 0, band.alpha);
      final x = band.start + band.speed * t;
      canvas.drawImage(band.image, Offset(SkyMotion.wrap(x, SkyGeometry.width + w) - w, band.y), paint);
      if (assets.fogThick) {
        canvas.drawImage(band.image, Offset(SkyMotion.wrap(x + 1100, SkyGeometry.width + w) - w, band.y + 50), paint);
      }
    }
    paint.color = const Color(0xFF000000);
  }

  /// Every bird in view in one call: the original sky's flight paths (speed, waves, swoops, nose tilt),
  /// with six paper birds. Wings flap up and down, then the bird glides with them open.
  static void _birds(Canvas canvas, ChristmasAssets assets, ChristmasSprites sprites, double t) {
    const cell = ChristmasLook.birdCell;
    for (final slot in assets.birds) {
      final pose = SkyMotion.bird(slot, t);
      if (pose == null) continue;
      final species = pose.colour % ChristmasLook.birdSpecies.length;
      final row = species * 2 + (pose.direction < 0 ? 1 : 0);
      final wing = ChristmasMotion.wing(slot, t);
      _add(
        Rect.fromLTWH(wing * cell, row * cell, cell, cell),
        pose.x,
        pose.y,
        slot.scale * ChristmasLook.birdShown / ChristmasLook.birdWidth,
        const Color(0xFFFFFFFF),
        turn: pose.rotation,
        anchor: ChristmasLook.birdAnchor,
      );
    }
    _flush(canvas, sprites.birds, tint: false);
  }

  /// Santa's team is one picture on a grid of [_santaCols] x [_santaRows] squares, bent a little each frame.
  static const _santaCols = 60, _santaRows = 26;
  static final _santaXy = Float32List((_santaCols + 1) * (_santaRows + 1) * 2);
  static final _santaUv = Float32List((_santaCols + 1) * (_santaRows + 1) * 2);
  static final _santaIndices = _gridIndices(_santaCols, _santaRows);
  static ui.Image? _santaShaderOf;
  static final _santaPaint = Paint();

  static Uint16List _gridIndices(int cols, int rows) {
    final out = Uint16List(cols * rows * 6);
    var k = 0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final a = r * (cols + 1) + c, b = a + cols + 1;
        for (final v in [a, a + 1, b, a + 1, b + 1, b]) {
          out[k++] = v;
        }
      }
    }
    return out;
  }

  /// Santa's sleigh and reindeer crossing the night sky on a smooth arc, leaning with it, with a trail of
  /// golden sparks. The team is a single drawing that bends as the reindeer gallop
  /// ([ChristmasMotion.santaBend]), so the reins stay joined whatever they do (1.5.4).
  static void _santa(Canvas canvas, ChristmasSprites sprites, double t) {
    final (sx, sy) = ChristmasMotion.santa(t);
    if (sx < -500 || sx > SkyGeometry.width + 40) return;
    canvas
      ..save()
      ..translate(sx, sy);
    for (var i = 0; i < 10; i++) {
      final (a, dx, dy, s) = ChristmasMotion.trail(t, i);
      _glow(8 + dx, 70 + (i * 37 % 30) + dy, (4 + i % 5) * s, const Color(0xFFFFECAA).withValues(alpha: .95 * a));
    }
    _flush(canvas, sprites.dot, blend: BlendMode.plus);
    final (dy, rock) = ChristmasMotion.sled(t);
    const pad = ChristmasLook.santaPad;
    const centre = Offset(ChristmasLook.santaWidth / 2, ChristmasLook.santaHeight / 2);
    canvas
      ..translate(centre.dx, centre.dy + dy)
      ..rotate(ChristmasMotion.santaBank(t) + rock)
      ..translate(-centre.dx, -centre.dy);
    final team = sprites.santa;
    if (!identical(_santaShaderOf, team)) {
      _santaShaderOf = team;
      _santaPaint.shader = ui.ImageShader(
        team,
        TileMode.decal,
        TileMode.decal,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.medium,
      );
    }
    final w = team.width / _santaCols, h = team.height / _santaRows;
    var k = 0;
    for (var r = 0; r <= _santaRows; r++) {
      for (var c = 0; c <= _santaCols; c++) {
        final u = c * w, v = r * h, x = u - pad, y = v - pad;
        final (bx, by) = ChristmasMotion.santaBend(x, y, t);
        _santaUv[k] = u;
        _santaXy[k++] = x + bx;
        _santaUv[k] = v;
        _santaXy[k++] = y + by;
      }
    }
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      _santaXy,
      textureCoordinates: _santaUv,
      indices: _santaIndices,
    );
    canvas
      ..drawVertices(mesh, BlendMode.srcOver, _santaPaint)
      ..restore();
    mesh.dispose();
  }

  static final _lines = Float32List(4 * 240);

  /// Rain as in the original sky: short rounded dashes, far and near layers, falling to [bottom].
  static void _rain(Canvas canvas, ChristmasAssets assets, double t, double bottom) {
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
        final y = SkyMotion.wrap(d[o + 1] + d[o + 2] * t, bottom + len) - len;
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

  /// Snow as in the original sky: flat round flakes in 3 size groups that sway as they fall.
  static void _snow(Canvas canvas, ChristmasAssets assets, double t, double bottom) {
    final snow = assets.snow;
    if (snow == null) return;
    for (var g = 0; g < snow.length; g++) {
      final p = snow[g];
      if (p.count == 0) continue;
      final n = math.min(p.count, _lines.length ~/ 2);
      final d = p.data;
      for (var i = 0; i < n; i++) {
        final o = i * 7, radius = d[o + 6];
        _lines[i * 2 + 1] = SkyMotion.wrap(d[o + 1] + d[o + 2] * t, bottom - 5) - 5;
        _lines[i * 2] = SkyMotion.wrap(
          d[o] + math.sin(t * d[o + 4] + d[o + 5]) * d[o + 3] + 5 * t * (radius / 3),
          SkyGeometry.width,
        );
      }
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.sublistView(_lines, 0, n * 2),
        Paint()
          ..color = Color.fromRGBO(255, 255, 255, .55 + g * .18)
          ..strokeWidth = d[6] * 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }
}
