import 'package:flutter/material.dart';

import '../../domain/app_entry.dart';
import '../../ui/hd_tokens.dart';
import 'app_tile.dart';
import 'grid_navigation.dart';
import 'scroll_reveal.dart';

/// Every visible app that is not in the dock, five per row. Only rows on screen are built. Scrolls to
/// keep the highlighted row fully inside the safe margins; rows below may run past the bottom margin.
class AppGrid extends StatefulWidget {
  const AppGrid({
    super.key,
    required this.apps,
    required this.height,
    this.focusedIndex,
    this.liftedIndex,
    this.instant = false,
    this.controller,
    this.bottomReserve = HdTokens.marginV,
  });

  static const width =
      GridNavigation.columns * HdTokens.tileWidth +
      (GridNavigation.columns - 1) * HdTokens.tileGap +
      2 * HdTokens.rowInset;
  static const _rowExtent = HdTokens.tileHeight + HdTokens.tileGap;

  final List<AppEntry> apps;
  final double height;
  final int? focusedIndex;
  final int? liftedIndex;
  final bool instant;

  /// Scroll position, owned by the home screen so its gliding frame can follow it. Null: owns its own.
  final ScrollController? controller;

  /// How far the bottom of this grid runs past the safe margin; the highlighted row stays above it.
  final double bottomReserve;

  @override
  State<AppGrid> createState() => _AppGridState();
}

class _AppGridState extends State<AppGrid> {
  late final ScrollController _controller = widget.controller ?? ScrollController();

  @override
  void didUpdateWidget(AppGrid old) {
    super.didUpdateWidget(old);
    final target = widget.liftedIndex ?? widget.focusedIndex;
    final previous = old.liftedIndex ?? old.focusedIndex;
    if (target == previous) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_controller.hasClients) return;
      if (target == null) {
        // Grid closing: scroll back to the top while it slides down.
        _controller.animateTo(0, duration: HdTokens.gridSlideDuration, curve: HdTokens.slideCurve);
        return;
      }
      final start = HdTokens.rowInset + GridNavigation.rowOf(target) * AppGrid._rowExtent;
      revealRange(
        _controller,
        start,
        start + HdTokens.tileHeight,
        instant: widget.instant,
        trailing: HdTokens.rowInset + widget.bottomReserve,
      );
    });
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.apps.isEmpty) {
      return const SizedBox(
        width: AppGrid.width,
        child: Padding(
          padding: EdgeInsets.all(HdTokens.rowInset),
          child: Text(
            'All your apps are in the dock or hidden. Unhide apps in Settings.',
            style: HdTokens.bodySecondary,
          ),
        ),
      );
    }
    return SizedBox(
      width: AppGrid.width,
      height: widget.height,
      child: GridView.builder(
        controller: _controller,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(HdTokens.rowInset),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: GridNavigation.columns,
          mainAxisSpacing: HdTokens.tileGap,
          crossAxisSpacing: HdTokens.tileGap,
          mainAxisExtent: HdTokens.tileHeight,
        ),
        itemCount: widget.apps.length,
        itemBuilder: (context, i) => AppTile(
          key: ValueKey(widget.apps[i].packageName),
          app: widget.apps[i],
          focused: widget.focusedIndex == i,
          lifted: widget.liftedIndex == i,
          instant: widget.instant,
        ),
      ),
    );
  }
}
