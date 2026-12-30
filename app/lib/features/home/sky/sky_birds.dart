import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Canvas, Color, Offset, Paint, Path, Rect;

import 'sky_specs.dart';

enum BirdCrest { curl, leaves, plumes, mohawk, spikes, tuft }

enum BirdTail { round, fan, ribbon }

enum BirdPattern { bib, mask, scales, stripes, dots }

/// One bird character: colours plus the crest, tail and chest pattern it is drawn with.
class BirdLook {
  const BirdLook({
    required this.top,
    required this.bottom,
    required this.line,
    required this.wing,
    required this.beak,
    required this.crest,
    required this.crestColour,
    required this.tail,
    required this.tailColour,
    required this.pattern,
    required this.mark,
    this.mark2 = const Color(0xFFFFFFFF),
    this.bigBeak = false,
  });

  /// Body gradient, back to belly.
  final Color top, bottom;
  final Color line, wing, beak, crestColour, tailColour;
  final BirdCrest crest;
  final BirdTail tail;
  final BirdPattern pattern;

  /// Pattern colours.
  final Color mark, mark2;
  final bool bigBeak;
}

/// The six characters of the Original theme. Our own designs.
const birdLooks = [
  // Ember
  BirdLook(
    top: Color(0xFFF2694A),
    bottom: Color(0xFFB02F45),
    line: Color(0xFF4A1A26),
    wing: Color(0xFFFFB545),
    beak: Color(0xFFFFD05A),
    crest: BirdCrest.curl,
    crestColour: Color(0xFFFFB545),
    tail: BirdTail.round,
    tailColour: Color(0xFFD8433F),
    pattern: BirdPattern.bib,
    mark: Color(0xFFFFE6C2),
  ),
  // Lagoon
  BirdLook(
    top: Color(0xFF2FBCAE),
    bottom: Color(0xFF0F6480),
    line: Color(0xFF0B3446),
    wing: Color(0xFFFF8A5C),
    beak: Color(0xFFFF7A59),
    crest: BirdCrest.leaves,
    crestColour: Color(0xFFFFD45E),
    tail: BirdTail.fan,
    tailColour: Color(0xFF14788C),
    pattern: BirdPattern.mask,
    mark: Color(0xFFFFD45E),
    mark2: Color(0xFF9BE8D8),
  ),
  // Plum
  BirdLook(
    top: Color(0xFFA06BE0),
    bottom: Color(0xFF54309C),
    line: Color(0xFF2C1758),
    wing: Color(0xFFFF9AC4),
    beak: Color(0xFFFFC857),
    crest: BirdCrest.plumes,
    crestColour: Color(0xFFFF9AC4),
    tail: BirdTail.ribbon,
    tailColour: Color(0xFF7A48C4),
    pattern: BirdPattern.scales,
    mark: Color(0xFFFFB7D5),
    mark2: Color(0xFFE07AB0),
  ),
  // Sunny
  BirdLook(
    top: Color(0xFFFFD84D),
    bottom: Color(0xFFF0872A),
    line: Color(0xFF6B3410),
    wing: Color(0xFFE8583C),
    beak: Color(0xFFE8583C),
    crest: BirdCrest.mohawk,
    crestColour: Color(0xFFE8583C),
    tail: BirdTail.fan,
    tailColour: Color(0xFFF09A2E),
    pattern: BirdPattern.stripes,
    mark: Color(0xFFC9601C),
    mark2: Color(0xFFFFF2B8),
  ),
  // Midnight
  BirdLook(
    top: Color(0xFF4672D8),
    bottom: Color(0xFF1B2A72),
    line: Color(0xFF0E1740),
    wing: Color(0xFF86D6FF),
    beak: Color(0xFFFFB04A),
    crest: BirdCrest.spikes,
    crestColour: Color(0xFF86D6FF),
    tail: BirdTail.fan,
    tailColour: Color(0xFF2B459F),
    pattern: BirdPattern.dots,
    mark: Color(0xFFCFE9FF),
    mark2: Color(0xFF86D6FF),
  ),
  // Toco
  BirdLook(
    top: Color(0xFF46566F),
    bottom: Color(0xFF1A2234),
    line: Color(0xFF0C111C),
    wing: Color(0xFF3CC9A7),
    beak: Color(0xFFFF9B3D),
    crest: BirdCrest.tuft,
    crestColour: Color(0xFF2B364A),
    tail: BirdTail.round,
    tailColour: Color(0xFFE2504A),
    pattern: BirdPattern.bib,
    mark: Color(0xFFFFF3DC),
    bigBeak: true,
  ),
];

/// Draws the birds into the shared sprite sheet. Nothing here runs per frame.
abstract final class SkyBirds {
  static const double sheetWidth = SkyGeometry.birdCell * 3;
  static final double sheetHeight = SkyGeometry.birdCell * 2 * birdLooks.length;

  /// Wing angle of each frame: up, level, down.
  static const _wings = [-.95, -.1, .65];

  /// Rows: each look facing right, then left. Columns: the wing frames. Every bird must keep clear of
  /// its cell's edges, or a sliver of it shows up beside the bird in the next cell.
  static void paintSheet(Canvas canvas) {
    const cell = SkyGeometry.birdCell, scale = SkyGeometry.birdSheetScale;
    for (var i = 0; i < birdLooks.length; i++) {
      for (var dir = 0; dir < 2; dir++) {
        for (var frame = 0; frame < _wings.length; frame++) {
          canvas
            ..save()
            ..translate((frame + .5) * cell, (i * 2 + dir + .5) * cell)
            ..scale(dir == 1 ? -scale : scale, scale);
          _BirdPen(canvas, birdLooks[i]).draw(_wings[frame]);
          canvas.restore();
        }
      }
    }
  }
}

/// Draws one bird facing right around the origin, in design px (body about 46 x 41).
class _BirdPen {
  _BirdPen(this.canvas, this.look);

  final Canvas canvas;
  final BirdLook look;

  static const _white = Color(0xFFFFFFFF);

  static final Path _body = Path()
    ..moveTo(22, 0)
    ..cubicTo(22, 13, 11, 21, -2, 21)
    ..cubicTo(-15, 21, -23, 12, -24, 1)
    ..cubicTo(-23, -12, -12, -20, 1, -20)
    ..cubicTo(14, -20, 22, -11, 22, 0)
    ..close();

  void draw(double wing) {
    _tail();
    _crest();
    canvas
      ..drawPath(
        _body,
        Paint()..shader = ui.Gradient.linear(const Offset(-4, -20), const Offset(2, 21), [look.top, look.bottom]),
      )
      ..save()
      ..clipPath(_body);
    _pattern();
    canvas
      ..drawArc(
        Rect.fromCircle(center: const Offset(-2, 2), radius: 19),
        -2.6,
        1.1,
        false,
        _stroke(4, _white.withValues(alpha: .22)),
      )
      ..restore()
      ..drawPath(_body, _stroke(2.4));
    _eye(const Offset(18.2, -8.5), 4.2, 5.6, 19.6, 2);
    look.bigBeak ? _bigBeak() : _beak();
    _eye(const Offset(8.5, -7), 7.2, 7.6, 11, 3);
    _wing(wing);
  }

  Paint _stroke(double width, [Color? colour]) => Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = ui.StrokeJoin.round
    ..strokeCap = ui.StrokeCap.round
    ..color = colour ?? look.line;

  void _shape(Path path, Color fill, double outline) => canvas
    ..drawPath(path, Paint()..color = fill)
    ..drawPath(path, _stroke(outline));

  void _dot(double x, double y, double r, Color colour) =>
      canvas.drawCircle(Offset(x, y), r, Paint()..color = colour);

  static Path _oval(double x, double y, double rx, double ry) =>
      Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2));

  /// Runs [paint] with the origin at ([x], [y]), turned by [angle].
  void _at(double x, double y, double angle, void Function() paint) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(angle);
    paint();
    canvas.restore();
  }

  /// A pointed feather growing from ([x], [y]) in direction [angle].
  void _feather(double x, double y, double angle, double length, double width, Color fill) => _at(
    x,
    y,
    angle,
    () => _shape(
      Path()
        ..cubicTo(length * .3, -width, length * .85, -width * .8, length, 0)
        ..cubicTo(length * .85, width * .8, length * .3, width, 0, 0)
        ..close(),
      fill,
      2,
    ),
  );

  void _tail() {
    final colour = look.tailColour;
    switch (look.tail) {
      case BirdTail.round:
        _feather(-18, 3, math.pi - .15, 19, 6, colour);
        _feather(-18, -2, math.pi + .3, 20, 6, colour);
      case BirdTail.fan:
        for (final a in const [-.5, .0, .5]) {
          _feather(-17, 1, math.pi + a, 21, 5.5, colour);
        }
      case BirdTail.ribbon:
        for (final (d, c) in [(6.0, look.wing), (.0, colour)]) {
          _shape(
            Path()
              ..moveTo(-18, -3 + d)
              ..cubicTo(-28, -12 + d, -33, 2 + d, -43, -6 + d)
              ..cubicTo(-36, 7 + d, -28, 2 + d, -19, 4 + d)
              ..close(),
            c,
            2,
          );
        }
    }
  }

  void _crest() {
    final colour = look.crestColour;
    switch (look.crest) {
      case BirdCrest.curl:
        final curl = Path()
          ..moveTo(-3, -18)
          ..cubicTo(-8, -33, 10, -36, 11, -27)
          ..cubicTo(11, -22, 4, -22, 5, -26);
        canvas
          ..drawPath(curl, _stroke(6.6))
          ..drawPath(curl, _stroke(3, colour));
      case BirdCrest.leaves:
        _feather(-5, -16, -2.35, 15, 4, colour);
        _feather(-1, -16, -1.9, 18, 4, colour);
        _feather(3, -16, -1.45, 16, 4, colour);
      case BirdCrest.plumes:
        _feather(-2, -16, -2.75, 27, 4.2, colour);
        _feather(1, -17, -2.3, 23, 4.2, look.top);
      case BirdCrest.mohawk:
        _shape(
          Path()
            ..moveTo(-17, -10)
            ..quadraticBezierTo(-20, -21, -11, -19)
            ..quadraticBezierTo(-11, -30, -3, -21)
            ..quadraticBezierTo(0, -32, 5, -20)
            ..quadraticBezierTo(10, -27, 10, -15)
            ..close(),
          colour,
          2.2,
        );
      case BirdCrest.spikes:
        _feather(-9, -14, -2.75, 20, 3.6, colour);
        _feather(-4, -16, -2.4, 19, 3.6, colour);
        _feather(1, -17, -2, 16, 3.6, colour);
      case BirdCrest.tuft:
        _feather(-5, -16, -2.5, 11, 3.4, colour);
        _feather(-5, -16, -2.1, 13, 3.4, colour);
    }
  }

  /// Chest and back markings, clipped to the body.
  void _pattern() {
    final mark = Paint()..color = look.mark;
    switch (look.pattern) {
      case BirdPattern.bib:
        _at(12, 11, -.5, () => canvas.drawPath(_oval(0, 0, 15, 12), mark));
      case BirdPattern.mask:
        _at(14, -6, .15, () => canvas.drawPath(_oval(0, 0, 15, 12), mark));
        for (final (x, y, r) in const [
          (-2.0, 14.0, 1.7),
          (5.0, 16.0, 1.5),
          (11.0, 12.0, 1.6),
          (-9.0, 15.0, 1.4),
          (3.0, 10.0, 1.3),
          (-14.0, -7.0, 1.6),
          (-9.0, -12.0, 1.4),
          (-17.0, -1.0, 1.3),
        ]) {
          _dot(x, y, r, look.mark2);
        }
      case BirdPattern.scales:
        canvas
          ..save()
          ..translate(10, 12)
          ..rotate(-.45)
          ..clipPath(_oval(0, 0, 16, 11))
          ..rotate(.45)
          ..translate(-10, -12);
        canvas.drawRect(const Rect.fromLTWH(-25, -10, 60, 40), mark);
        final edge = _stroke(1.7, look.mark2);
        for (var row = 0; row < 5; row++) {
          for (var i = 0; i < 7; i++) {
            final centre = Offset(-10 + i * 6.4 + (row % 2) * 3.2, 2 + row * 4.4);
            canvas.drawArc(Rect.fromCircle(center: centre, radius: 3.2), 0, math.pi, false, edge);
          }
        }
        canvas.restore();
      case BirdPattern.stripes:
        for (final (x, end) in const [(-19.0, -5.0), (-12.0, -4.0), (-5.0, -3.0)]) {
          canvas.drawPath(
            Path()
              ..moveTo(x + 3, -22)
              ..quadraticBezierTo(x - 4, -12, x + 1, end),
            _stroke(3, look.mark),
          );
        }
        _at(9, 17, -.35, () => canvas.drawPath(_oval(0, 0, 14, 8), Paint()..color = look.mark2));
      case BirdPattern.dots:
        for (final (x, y, r) in const [
          (-15.0, -5.0, 1.8),
          (-9.0, -11.0, 1.5),
          (-3.0, 15.0, 2.0),
          (4.0, 11.0, 1.5),
          (10.0, 15.0, 1.8),
          (-11.0, 12.0, 1.5),
          (-18.0, 4.0, 1.3),
          (16.0, 9.0, 1.4),
          (3.0, 18.0, 1.1),
        ]) {
          _dot(x, y, r, look.mark);
        }
        _dot(12, 4, 4.5, look.mark2.withValues(alpha: .55));
    }
  }

  void _eye(Offset c, double rx, double ry, double pupilX, double pupil) {
    _shape(_oval(c.dx, c.dy, rx, ry), _white, 1.7);
    _dot(pupilX, c.dy + .3, pupil, const Color(0xFF17131A));
    _dot(pupilX + pupil * .3, c.dy - pupil * .4, pupil * .36, _white);
  }

  void _beak() => _shape(
    Path()
      ..moveTo(18.5, -2.5)
      ..quadraticBezierTo(26, -3, 31, 2.5)
      ..quadraticBezierTo(25, 7, 18.5, 6)
      ..close(),
    look.beak,
    1.8,
  );

  /// The toucan's beak: yellow, orange and a dark tip.
  void _bigBeak() {
    final beak = Path()
      ..moveTo(17, -4)
      ..cubicTo(27, -10, 41, -5, 42, 8)
      ..cubicTo(36, 8, 27, 9, 18, 8)
      ..close();
    canvas
      ..drawPath(beak, Paint()..color = look.beak)
      ..save()
      ..clipPath(beak)
      ..drawRect(const Rect.fromLTWH(16, -12, 9, 24), Paint()..color = const Color(0xFFFFD95E))
      ..drawPath(_oval(43, 6, 7, 9), Paint()..color = const Color(0xFF20242F))
      ..restore()
      ..drawPath(beak, _stroke(2))
      ..drawPath(
        Path()
          ..moveTo(20, 3)
          ..quadraticBezierTo(29, 1, 37, 5),
        _stroke(1.3),
      );
  }

  void _wing(double angle) => _at(-1, 3, angle, () {
    _shape(
      Path()
        ..moveTo(2, -2)
        ..cubicTo(-3, -9, -15, -9, -24, -3)
        ..quadraticBezierTo(-21, -1, -21.5, 1)
        ..quadraticBezierTo(-18, 2, -18, 5)
        ..quadraticBezierTo(-14, 5, -12, 7.5)
        ..cubicTo(-5, 8, 2, 5, 2, -2)
        ..close(),
      look.wing,
      2.1,
    );
    final line = _stroke(1.2, look.line.withValues(alpha: .45));
    canvas
      ..drawLine(const Offset(-6, -2), const Offset(-15, -2.5), line)
      ..drawLine(const Offset(-5, 2), const Offset(-12, 3), line);
  });
}
