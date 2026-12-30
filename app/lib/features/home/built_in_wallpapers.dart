import 'package:flutter/widgets.dart';

/// A soft round patch of colour on an abstract wallpaper.
class _Blob {
  const _Blob(this.centre, this.radius, this.colour);

  final Alignment centre;
  final double radius;
  final Color colour;
}

/// One wallpaper drawn in code: a dark three-colour diagonal gradient, plus soft colour patches for the
/// abstract ones. No picture files, so no download size. Home screen only (the screensaver has no
/// wallpaper background since 1.2.1).
class BuiltInWallpaperSpec {
  const BuiltInWallpaperSpec(this.id, this.name, this.base, [this._blobs = const []]);

  final String id;
  final String name;

  /// Top-left to bottom-right.
  final List<Color> base;
  final List<_Blob> _blobs;

  static const all = [
    BuiltInWallpaperSpec('gradient-1', 'Midnight', [Color(0xFF26324A), Color(0xFF151B27), Color(0xFF0B0D10)]),
    BuiltInWallpaperSpec('gradient-2', 'Deep teal', [Color(0xFF14404A), Color(0xFF0E2329), Color(0xFF080C0E)]),
    BuiltInWallpaperSpec('gradient-3', 'Plum', [Color(0xFF3D2648), Color(0xFF1F1628), Color(0xFF0B0A10)]),
    BuiltInWallpaperSpec('gradient-4', 'Ember', [Color(0xFF4A2B1F), Color(0xFF241710), Color(0xFF0D0A08)]),
    BuiltInWallpaperSpec(
      'abstract-1',
      'Aurora',
      [Color(0xFF0E1A22), Color(0xFF0A1218), Color(0xFF07090C)],
      [
        _Blob(Alignment(-0.6, -0.7), 0.9, Color(0x6626B5A0)),
        _Blob(Alignment(0.5, -0.3), 0.8, Color(0x555B4BD6)),
        _Blob(Alignment(0.9, 0.9), 0.7, Color(0x33208A9C)),
      ],
    ),
    BuiltInWallpaperSpec(
      'abstract-2',
      'Dusk',
      [Color(0xFF1A1830), Color(0xFF12111F), Color(0xFF09090F)],
      [_Blob(Alignment(-0.8, 0.8), 0.9, Color(0x55E0703A)), _Blob(Alignment(0.7, -0.6), 0.8, Color(0x553A63D6))],
    ),
    BuiltInWallpaperSpec(
      'abstract-3',
      'Nebula',
      [Color(0xFF1B1024), Color(0xFF110B19), Color(0xFF08060C)],
      [
        _Blob(Alignment(0.3, -0.8), 0.8, Color(0x55C0399A)),
        _Blob(Alignment(-0.7, 0.2), 0.9, Color(0x442F56C8)),
        _Blob(Alignment(0.8, 0.7), 0.6, Color(0x337A3BD0)),
      ],
    ),
  ];

  static BuiltInWallpaperSpec byId(String id) => all.firstWhere((w) => w.id == id, orElse: () => all.first);
}

/// Paints a [BuiltInWallpaperSpec] to fill its box. Used full screen and for the small previews.
class BuiltInWallpaperView extends StatelessWidget {
  const BuiltInWallpaperView({super.key, required this.spec});

  final BuiltInWallpaperSpec spec;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: spec.base),
          ),
        ),
        for (final blob in spec._blobs)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: blob.centre,
                radius: blob.radius,
                colors: [blob.colour, blob.colour.withValues(alpha: 0)],
              ),
            ),
          ),
      ],
    );
  }
}
