import 'package:flutter/material.dart';

import '../../ui/hd_tokens.dart';
import 'app_tile.dart';

/// The one white-edged glass frame that slides from tile to tile (Full motion). [target] gives the
/// highlighted tile's unscaled rectangle in the parent's coordinates using the current scroll offsets; it
/// is read on every frame (through [scroll]), so the frame follows the dock and grid as they scroll.
/// A change of [targetId] glides the frame from where it is (180 ms easeOutCubic, transform only);
/// with [instant] (arrow key held) it snaps.
class GlideFrame extends StatefulWidget {
  const GlideFrame({
    super.key,
    required this.target,
    required this.targetId,
    required this.scroll,
    this.instant = false,
  });

  static const duration = Duration(milliseconds: 180);
  static const curve = Curves.easeOutCubic;

  final Rect Function() target;
  final Object targetId;
  final Listenable scroll;
  final bool instant;

  /// The frame's rectangle round a tile at [tile]: the tile scaled to 1.1 about its centre, plus the
  /// outline gap and width (which scale with it, like a tile's own outline).
  static Rect frameRect(Rect tile) => Rect.fromCenter(
    center: tile.center,
    width: (tile.width + 2 * TileFrame.outlineOffset) * HdTokens.focusScale,
    height: (tile.height + 2 * TileFrame.outlineOffset) * HdTokens.focusScale,
  );

  @override
  State<GlideFrame> createState() => GlideFrameState();
}

class GlideFrameState extends State<GlideFrame> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: GlideFrame.duration, value: 1);
  late Listenable _animation = Listenable.merge([_controller, widget.scroll]);
  Rect? _from;
  Rect? _shown;

  /// Where the frame is drawn now (for tests).
  Rect? get shownRect => _shown;

  @override
  void didUpdateWidget(GlideFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (old.scroll != widget.scroll) _animation = Listenable.merge([_controller, widget.scroll]);
    if (old.targetId == widget.targetId) return;
    if (widget.instant || _shown == null) {
      _from = null;
      _controller.value = 1;
    } else {
      _from = _shown;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _animation,
        child: const _Glass(),
        builder: (context, child) {
          final target = GlideFrame.frameRect(widget.target());
          final from = _from;
          final rect = from == null || _controller.isCompleted
              ? target
              : Rect.lerp(from, target, GlideFrame.curve.transform(_controller.value))!;
          _shown = rect;
          // Every tile is the same size, so only the position moves: one translation.
          return Transform.translate(
            offset: rect.topLeft,
            child: SizedBox.fromSize(size: rect.size, child: child),
          );
        },
      ),
    );
  }
}

/// White 4 px edge (scaled like a focused tile's outline) with a faint light across the top.
class _Glass extends StatelessWidget {
  const _Glass();

  static const _radius = (HdTokens.tileRadius + TileFrame.outlineOffset) * HdTokens.focusScale;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: HdTokens.focus, width: HdTokens.outlineWidth * HdTokens.focusScale),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.35],
          colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
        ),
      ),
    );
  }
}
