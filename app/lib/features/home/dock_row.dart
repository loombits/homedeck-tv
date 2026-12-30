import 'package:flutter/material.dart';

import '../../domain/app_entry.dart';
import '../../ui/hd_tokens.dart';
import 'app_tile.dart';
import 'scroll_reveal.dart';

/// The favourites dock: up to 8 app tiles and the Settings gear, in one row that scrolls sideways to keep
/// the highlighted tile inside the safe margins. A faint fade on the right shows more tiles are off screen.
class DockRow extends StatefulWidget {
  const DockRow({
    super.key,
    required this.apps,
    this.focusedIndex,
    this.liftedIndex,
    this.instant = false,
    this.controller,
    this.showEmptyHint = true,
  });

  /// Viewport width: the full safe width.
  static const width = HdTokens.safeWidth;
  static const height = HdTokens.tileHeight + 2 * HdTokens.rowInset;
  static const _extent = HdTokens.tileWidth + HdTokens.tileGap;

  final List<AppEntry> apps;

  /// Highlighted tile; `apps.length` is the gear. Null when the highlight is elsewhere.
  final int? focusedIndex;
  final int? liftedIndex;
  final bool instant;

  /// Scroll position, owned by the home screen so its gliding frame can follow it. Null: owns its own.
  final ScrollController? controller;

  /// "Long-press an app..." next to the gear when the dock is empty.
  final bool showEmptyHint;

  @override
  State<DockRow> createState() => _DockRowState();
}

class _DockRowState extends State<DockRow> {
  late final ScrollController _controller = widget.controller ?? ScrollController();

  @override
  void didUpdateWidget(DockRow old) {
    super.didUpdateWidget(old);
    final target = widget.liftedIndex ?? widget.focusedIndex;
    if (target != null && target != (old.liftedIndex ?? old.focusedIndex)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final start = HdTokens.rowInset + target * DockRow._extent;
        revealRange(_controller, start, start + HdTokens.tileWidth, instant: widget.instant);
      });
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.apps.length + 1;
    final contentWidth = 2 * HdTokens.rowInset + count * DockRow._extent - HdTokens.tileGap;
    return SizedBox(
      width: DockRow.width,
      height: DockRow.height,
      child: Stack(
        children: [
          ListView.builder(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(HdTokens.rowInset),
            itemExtent: DockRow._extent,
            itemCount: count,
            itemBuilder: (context, i) {
              final focused = widget.focusedIndex == i;
              final tile = i == widget.apps.length
                  ? GearTile(focused: focused, instant: widget.instant)
                  : AppTile(
                      key: ValueKey(widget.apps[i].packageName),
                      app: widget.apps[i],
                      focused: focused,
                      instant: widget.instant,
                      lifted: widget.liftedIndex == i,
                    );
              return Align(alignment: Alignment.centerLeft, child: tile);
            },
          ),
          if (widget.apps.isEmpty && widget.showEmptyHint)
            const Positioned(
              left: HdTokens.rowInset + DockRow._extent + 16,
              top: 0,
              bottom: 0,
              child: Center(child: Text('Long-press an app and choose Add to favourites', style: HdTokens.body)),
            ),
          if (contentWidth > DockRow.width)
            Positioned(
              right: 0,
              top: HdTokens.rowInset,
              bottom: HdTokens.rowInset,
              width: 120,
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  final offset = _controller.hasClients ? _controller.offset : 0.0;
                  final atEnd = offset >= contentWidth - DockRow.width - 1;
                  return atEnd ? const SizedBox.shrink() : const IgnorePointer(child: _EdgeFade());
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _EdgeFade extends StatelessWidget {
  const _EdgeFade();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x000B0D10), Color(0x990B0D10)])),
  );
}
