import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/apps_repository.dart';
import '../../data/providers.dart';
import '../../domain/app_entry.dart';
import '../../ui/hd_tokens.dart';
import '../../ui/motion_scope.dart';

/// A dock or grid tile for an app; asks for its picture only while it is built.
class AppTile extends ConsumerWidget {
  const AppTile({super.key, required this.app, this.focused = false, this.instant = false, this.lifted = false});

  final AppEntry app;
  final bool focused;
  final bool instant;
  final bool lifted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TileFrame(
      focused: focused,
      instant: instant,
      lifted: lifted,
      child: AppTileContent(label: app.label, art: ref.watch(tileArtProvider(app)).value),
    );
  }
}

/// The Settings gear at the end of the dock.
class GearTile extends StatelessWidget {
  const GearTile({super.key, this.focused = false, this.instant = false});

  final bool focused;
  final bool instant;

  @override
  Widget build(BuildContext context) {
    return TileFrame(
      focused: focused,
      instant: instant,
      child: const _IconAndLabel(
        icon: Icon(Icons.settings_outlined, size: HdTokens.tileIcon, color: HdTokens.textPrimary),
        label: 'Settings',
      ),
    );
  }
}

/// What a tile shows: the wide banner filling it, or the icon centred with the name below.
/// Until the picture arrives, the name on a plain dark tile; the picture then fades in over 200 ms.
class AppTileContent extends StatelessWidget {
  const AppTileContent({super.key, required this.label, required this.art});

  final String label;
  final TileArt? art;

  @override
  Widget build(BuildContext context) {
    final art = this.art;
    if (art == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: HdTokens.tileLabel.copyWith(color: HdTokens.textSecondary),
          ),
        ),
      );
    }
    final pixelRatio = MediaQuery.devicePixelRatioOf(context) * HdTokens.focusScale;
    if (art.wide) {
      return ArtImage(bytes: art.bytes, cacheWidth: (HdTokens.tileWidth * pixelRatio).round(), fit: BoxFit.cover);
    }
    return _IconAndLabel(
      icon: SizedBox.square(
        dimension: HdTokens.tileIcon,
        child: ArtImage(bytes: art.bytes, cacheWidth: (HdTokens.tileIcon * pixelRatio).round()),
      ),
      label: label,
    );
  }
}

class _IconAndLabel extends StatelessWidget {
  const _IconAndLabel({required this.icon, required this.label});

  final Widget icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          const SizedBox(height: 8),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: HdTokens.tileLabel),
        ],
      ),
    );
  }
}

/// An in-memory picture that fades in (200 ms) once its first frame is decoded.
class ArtImage extends StatelessWidget {
  const ArtImage({super.key, required this.bytes, required this.cacheWidth, this.fit = BoxFit.contain});

  final Uint8List bytes;
  final int cacheWidth;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image.memory(
      bytes,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) => wasSynchronouslyLoaded
          ? child
          : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: HdTokens.fadeDuration, child: child),
    );
  }
}

/// Tile shape and focus treatment. Focused: scale 1.1 (150 ms, or at once while an arrow key is held),
/// a 4 px white outline 3 px outside the tile and a fixed soft shadow faded in by opacity. Unfocused: flat
/// 15% black overlay. In Full motion the outline is drawn by the home screen's gliding frame instead
/// ([MotionScope.glideDrawsOutline]) and a light sheen crosses the tile once when it is highlighted.
/// Lifted (Move mode): outline, arrows badge and a gentle wobble, with no scale change.
class TileFrame extends StatelessWidget {
  const TileFrame({super.key, required this.child, this.focused = false, this.instant = false, this.lifted = false});

  final Widget child;
  final bool focused;
  final bool instant;
  final bool lifted;

  static const outlineOffset = HdTokens.outlineGap + HdTokens.outlineWidth;
  static const shadow = BoxShadow(color: Color(0x99000000), blurRadius: 24, offset: Offset(0, 10));

  @override
  Widget build(BuildContext context) {
    final highlighted = focused || lifted;
    final outline = lifted || (focused && !MotionScope.glideDrawsOutlineOf(context));
    final sheen = focused && !lifted && !instant && MotionScope.effectsOf(context).sheen;
    final radius = BorderRadius.circular(HdTokens.tileRadius);
    Widget tile = Stack(
      clipBehavior: Clip.none,
      children: [
        // The shadow never animates its blur: one fixed shadow, faded in and out.
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: highlighted ? 1 : 0,
            duration: instant ? Duration.zero : HdTokens.focusDuration,
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: radius, boxShadow: const [shadow]),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(color: HdTokens.tile, borderRadius: radius),
          ),
        ),
        Positioned.fill(
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(fit: StackFit.expand, children: [child, if (sheen) const TileSheen()]),
          ),
        ),
        if (!highlighted)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(color: HdTokens.unfocusedOverlay, borderRadius: radius),
            ),
          ),
        if (outline)
          Positioned.fill(
            left: -outlineOffset,
            top: -outlineOffset,
            right: -outlineOffset,
            bottom: -outlineOffset,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: HdTokens.focus, width: HdTokens.outlineWidth),
                borderRadius: BorderRadius.circular(HdTokens.tileRadius + outlineOffset),
              ),
            ),
          ),
        if (lifted) const Positioned(top: -20, right: -20, child: _ArrowsBadge()),
      ],
    );
    tile = SizedBox(
      width: HdTokens.tileWidth,
      height: HdTokens.tileHeight,
      child: RepaintBoundary(child: tile),
    );
    if (lifted) return _Wobble(child: tile);
    return AnimatedScale(
      scale: focused ? HdTokens.focusScale : 1,
      duration: instant ? Duration.zero : HdTokens.focusDuration,
      curve: HdTokens.focusCurve,
      child: tile,
    );
  }
}

/// A narrow diagonal band of white light that crosses the tile once (450 ms, transform only) when the
/// tile becomes highlighted. It is created only when the key is not held, so it plays once on landing.
class TileSheen extends StatefulWidget {
  const TileSheen({super.key});

  static const duration = Duration(milliseconds: 450);

  @override
  State<TileSheen> createState() => _TileSheenState();
}

class _TileSheenState extends State<TileSheen> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: TileSheen.duration)..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          if (_controller.isCompleted) return const SizedBox.shrink();
          final t = Curves.easeInOut.transform(_controller.value);
          return FractionalTranslation(translation: Offset(-1 + 2 * t, 0), child: child);
        },
        child: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1, -0.4),
              end: Alignment(1, 0.4),
              stops: [0.35, 0.5, 0.65],
              colors: [Color(0x00FFFFFF), Color(0x38FFFFFF), Color(0x00FFFFFF)],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArrowsBadge extends StatelessWidget {
  const _ArrowsBadge();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(color: HdTokens.focus, shape: BoxShape.circle),
      child: Padding(
        padding: EdgeInsets.all(8),
        child: Icon(Icons.open_with, size: 32, color: HdTokens.background),
      ),
    );
  }
}

/// A small back-and-forth rotation (transform only) that marks the lifted tile.
class _Wobble extends StatefulWidget {
  const _Wobble({required this.child});

  final Widget child;

  @override
  State<_Wobble> createState() => _WobbleState();
}

class _WobbleState extends State<_Wobble> with SingleTickerProviderStateMixin {
  // ±1.2 degrees, in turns.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    lowerBound: -1.2 / 360,
    upperBound: 1.2 / 360,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _controller, child: widget.child);
}
