import 'package:flutter/material.dart';

import '../../data/apps_repository.dart';
import '../../domain/layout_state.dart';
import '../../domain/motion_effects.dart';
import '../../ui/focus_pill.dart';
import '../../ui/hd_tokens.dart';
import '../../ui/motion_scope.dart';
import '../app_menu/move_mode_controller.dart';
import 'app_grid.dart';
import 'clock_weather_corner.dart';
import 'dock_row.dart';
import 'glide_frame.dart';
import 'grid_navigation.dart';
import 'top_shelf.dart';
import 'tv_settings_button.dart';

/// Vertical layout of the home screen in design px. Closed: shelf, then dock, then the grid's first row
/// peeking in at the bottom. Open: everything moves up by [openShift] so the dock tiles sit at the top margin.
abstract final class HomeLayout {
  static const dockTop = HdTokens.marginV + TopShelf.height + 8;
  static const gridTop = dockTop + DockRow.height;
  static const openShift = dockTop - (HdTokens.marginV - HdTokens.rowInset);
  static const gridHeight = HdTokens.designHeight - (gridTop - openShift);
  static const shelfShift = openShift + 160;

  /// Unscaled rectangle of dock tile [index] (the gear is `dock length`), with the dock scrolled by [dockOffset].
  static Rect dockTile(int index, double dockOffset) => Rect.fromLTWH(
    HdTokens.marginH + HdTokens.rowInset + index * (HdTokens.tileWidth + HdTokens.tileGap) - dockOffset,
    dockTop + HdTokens.rowInset,
    HdTokens.tileWidth,
    HdTokens.tileHeight,
  );

  /// Unscaled rectangle of grid tile [index], with the grid scrolled by [gridOffset].
  static Rect gridTile(int index, double gridOffset) => Rect.fromLTWH(
    HdTokens.marginH + HdTokens.rowInset + (index % GridNavigation.columns) * (HdTokens.tileWidth + HdTokens.tileGap),
    gridTop + HdTokens.rowInset + GridNavigation.rowOf(index) * (HdTokens.tileHeight + HdTokens.tileGap) - gridOffset,
    HdTokens.tileWidth,
    HdTokens.tileHeight,
  );
}

/// Shelf, clock, dock and grid in one layer that slides up (transform only, 250 ms) when the grid opens.
/// In Full motion the gliding frame marks the highlighted tile and [entrance] fades and raises the
/// shelf, dock and grid one after another.
class HomeContent extends StatelessWidget {
  const HomeContent({
    super.key,
    required this.snapshot,
    required this.layout,
    required this.pos,
    required this.move,
    required this.instant,
    required this.effects,
    required this.entrance,
    required this.dockScroll,
    required this.gridScroll,
    required this.scrolls,
  });

  final AppsSnapshot snapshot;
  final LayoutState layout;
  final HomePos pos;
  final MoveModeController? move;
  final bool instant;
  final MotionEffects effects;
  final Animation<double> entrance;
  final ScrollController dockScroll;
  final ScrollController gridScroll;

  /// [dockScroll] and [gridScroll] merged once by the owner, so the glide frame keeps one listener.
  final Listenable scrolls;

  static double _offset(ScrollController c) => c.hasClients ? c.offset : 0;

  @override
  Widget build(BuildContext context) {
    final dock = [for (final p in layout.dock) ?snapshot.apps[p]];
    final grid = [for (final p in layout.order) ?snapshot.apps[p]];
    final lifting = move != null;
    final dockFocus = switch (pos) {
      DockPos(:final index) => index,
      _ => null,
    };
    final gridFocus = switch (pos) {
      GridPos(:final index) => index,
      _ => null,
    };
    final shelfApp = switch (pos) {
      DockPos(:final index) when index < dock.length => dock[index],
      GridPos(:final index) when index < grid.length => grid[index],
      ClockPos(:final returnDock) when returnDock < dock.length => dock[returnDock],
      TvSettingsPos(:final returnDock) when returnDock < dock.length => dock[returnDock],
      _ => null,
    };
    final glide = effects.glide && !lifting && (dockFocus != null || (gridFocus != null && gridFocus < grid.length));

    final top = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: HdTokens.contentLeft,
          top: HdTokens.marginV,
          child: EntranceRise(
            animation: entrance,
            step: 0,
            child: TopShelf(app: shelfApp),
          ),
        ),
        Positioned(
          right: HdTokens.marginH,
          top: HdTokens.marginV,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TvSettingsButton(focused: pos is TvSettingsPos),
              const SizedBox(width: 16),
              ClockWeatherCorner(focused: pos is ClockPos),
            ],
          ),
        ),
      ],
    );
    final rows = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: HdTokens.marginH,
          top: HomeLayout.dockTop,
          child: EntranceRise(
            animation: entrance,
            step: 1,
            child: DockRow(
              apps: dock,
              focusedIndex: lifting ? null : dockFocus,
              liftedIndex: lifting ? dockFocus : null,
              instant: instant,
              controller: dockScroll,
            ),
          ),
        ),
        Positioned(
          left: HdTokens.marginH,
          top: HomeLayout.gridTop,
          child: EntranceRise(
            animation: entrance,
            step: 2,
            child: AppGrid(
              apps: grid,
              height: HomeLayout.gridHeight,
              focusedIndex: lifting ? null : gridFocus,
              liftedIndex: lifting ? gridFocus : null,
              instant: instant,
              controller: gridScroll,
            ),
          ),
        ),
        if (glide)
          Positioned(
            left: 0,
            top: 0,
            child: GlideFrame(
              targetId: pos,
              instant: instant,
              scroll: scrolls,
              target: () => switch (pos) {
                GridPos(:final index) => HomeLayout.gridTile(index, _offset(gridScroll)),
                _ => HomeLayout.dockTile(dockFocus ?? 0, _offset(dockScroll)),
              },
            ),
          ),
      ],
    );

    // One animation value drives both translations; the shelf travels further so no part of it
    // (the app name) is left peeking above the dock.
    return MotionScope(
      effects: effects,
      glideDrawsOutline: glide,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: gridFocus != null ? 1 : 0),
        duration: HdTokens.gridSlideDuration,
        curve: HdTokens.slideCurve,
        builder: (context, t, _) => Stack(
          fit: StackFit.expand,
          children: [
            // The open grid sits on a darkened sky (the shade below the hills is only for the closed rows).
            if (t > 0) ColoredBox(color: HdTokens.background.withValues(alpha: .6 * t)),
            Transform.translate(offset: Offset(0, -t * HomeLayout.shelfShift), child: top),
            Transform.translate(offset: Offset(0, -t * HomeLayout.openShift), child: rows),
          ],
        ),
      ),
    );
  }
}

/// Entrance: fades and raises its child by 24 px over 300 ms, starting [step] x 60 ms into [animation]
/// (which runs [EntranceRise.total]). At the animation's end value (1) it draws the child as it is.
class EntranceRise extends StatelessWidget {
  const EntranceRise({super.key, required this.animation, required this.step, required this.child});

  static const part = Duration(milliseconds: 300);
  static const stagger = Duration(milliseconds: 60);
  static const total = Duration(milliseconds: 300 + 2 * 60);
  static const rise = 24.0;

  final Animation<double> animation;
  final int step;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = step * stagger.inMilliseconds / total.inMilliseconds;
    final end = (step * stagger.inMilliseconds + part.inMilliseconds) / total.inMilliseconds;
    final t = animation.drive(CurveTween(curve: Interval(start, end, curve: Curves.easeOutCubic)));
    // FadeTransition changes only the layer's opacity (no rebuild); the builder only moves the child.
    return FadeTransition(
      opacity: t,
      child: AnimatedBuilder(
        animation: t,
        child: child,
        builder: (context, child) => Transform.translate(offset: Offset(0, (1 - t.value) * rise), child: child),
      ),
    );
  }
}

/// Before the first app list arrives (wallpaper and clock only), or when it could not be read.
class EmptyContent extends StatelessWidget {
  const EmptyContent({super.key, required this.failed, required this.retryFocused});

  final bool failed;
  final bool retryFocused;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned(right: HdTokens.marginH, top: HdTokens.marginV, child: ClockWeatherCorner()),
        if (failed) ...[
          Positioned(
            left: HdTokens.marginH,
            right: HdTokens.marginH,
            top: HdTokens.marginV + TopShelf.height / 2,
            child: Center(
              child: IntrinsicWidth(
                child: FocusPill(label: "Couldn't load your apps. Press OK to try again.", focused: retryFocused),
              ),
            ),
          ),
          Positioned(
            left: HdTokens.marginH,
            top: HomeLayout.dockTop,
            child: DockRow(apps: const [], focusedIndex: retryFocused ? null : 0, showEmptyHint: false),
          ),
        ],
      ],
    );
  }
}
