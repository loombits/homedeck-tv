import 'dart:math' as math;

import '../../domain/layout_state.dart';
import '../../ui/hd_tokens.dart';

enum NavDirection { up, down, left, right }

/// Where the highlight is on the home screen.
sealed class HomePos {
  const HomePos();
}

/// A dock tile. `index == dock length` is the Settings gear at the end of the row.
/// [gridColumn] remembers the grid column the highlight came up from, so Down returns there.
final class DockPos extends HomePos {
  const DockPos(this.index, {this.gridColumn});

  final int index;
  final int? gridColumn;

  @override
  bool operator ==(Object other) => other is DockPos && other.index == index && other.gridColumn == gridColumn;

  @override
  int get hashCode => Object.hash(index, gridColumn);

  @override
  String toString() => 'DockPos($index, gridColumn: $gridColumn)';
}

/// A grid tile by its index in the grid order. [dockIndex] remembers the dock tile the highlight came
/// down from, so Up returns to it while the highlight stays in that column.
final class GridPos extends HomePos {
  const GridPos(this.index, {this.dockIndex});

  final int index;
  final int? dockIndex;

  @override
  bool operator ==(Object other) => other is GridPos && other.index == index && other.dockIndex == dockIndex;

  @override
  int get hashCode => Object.hash(index, dockIndex);

  @override
  String toString() => 'GridPos($index, dockIndex: $dockIndex)';
}

/// The clock corner; Down or Back returns to dock tile [returnDock].
final class ClockPos extends HomePos {
  const ClockPos(this.returnDock);

  final int returnDock;

  @override
  bool operator ==(Object other) => other is ClockPos && other.returnDock == returnDock;

  @override
  int get hashCode => returnDock.hashCode;

  @override
  String toString() => 'ClockPos($returnDock)';
}

/// The TV settings button left of the clock; Down or Back returns to dock tile [returnDock].
final class TvSettingsPos extends HomePos {
  const TvSettingsPos(this.returnDock);

  final int returnDock;

  @override
  bool operator ==(Object other) => other is TvSettingsPos && other.returnDock == returnDock;

  @override
  int get hashCode => returnDock.hashCode;

  @override
  String toString() => 'TvSettingsPos($returnDock)';
}

/// Pure focus rules for the home screen (design/functional/home-screen.md). No widgets, no state.
abstract final class GridNavigation {
  static const columns = HdTokens.gridColumns;

  static int columnOf(int index) => index % columns;

  static int rowOf(int index) => index ~/ columns;

  /// First highlight: first dock tile; if the dock is empty, first grid tile; otherwise the gear.
  static HomePos start(LayoutState layout) =>
      layout.dock.isEmpty && layout.order.isNotEmpty ? const GridPos(0) : const DockPos(0);

  /// The next position for an arrow press, or null when the highlight stays put (edges do not wrap).
  /// [dockCount] counts dock apps only (the gear is one more); [gridCount] counts grid tiles.
  static HomePos? next(HomePos pos, NavDirection direction, {required int dockCount, required int gridCount}) {
    switch (pos) {
      case DockPos(:final index, :final gridColumn):
        return switch (direction) {
          NavDirection.left => index > 0 ? DockPos(index - 1) : null,
          NavDirection.right => index < dockCount ? DockPos(index + 1) : null,
          NavDirection.up => ClockPos(index),
          NavDirection.down =>
            gridCount == 0
                ? null
                : GridPos(math.min(gridColumn ?? math.min(index, columns - 1), gridCount - 1), dockIndex: index),
        };
      case GridPos(:final index, :final dockIndex):
        final column = columnOf(index);
        return switch (direction) {
          NavDirection.left => column > 0 ? GridPos(index - 1) : null,
          NavDirection.right => column < columns - 1 && index + 1 < gridCount ? GridPos(index + 1) : null,
          NavDirection.up => index >= columns ? GridPos(index - columns, dockIndex: dockIndex) : toDock(pos, dockCount),
          NavDirection.down =>
            index + columns < gridCount
                ? GridPos(index + columns, dockIndex: dockIndex)
                : rowOf(index) < rowOf(gridCount - 1)
                ? GridPos(gridCount - 1, dockIndex: dockIndex)
                : null,
        };
      case ClockPos(:final returnDock):
        return switch (direction) {
          NavDirection.left => TvSettingsPos(returnDock),
          NavDirection.down => DockPos(returnDock),
          _ => null,
        };
      case TvSettingsPos(:final returnDock):
        return switch (direction) {
          NavDirection.right => ClockPos(returnDock),
          NavDirection.down => DockPos(returnDock),
          _ => null,
        };
    }
  }

  /// From the grid back to the dock (Up from the top row, or Back): the dock tile the highlight came
  /// down from if still in the same column, otherwise the dock tile above that column (or the gear).
  static DockPos toDock(GridPos pos, int dockCount) {
    final column = columnOf(pos.index);
    final origin = pos.dockIndex;
    final target = origin != null && math.min(origin, columns - 1) == column ? origin : column;
    return DockPos(math.min(target, dockCount), gridColumn: column);
  }

  /// Keeps the highlight on the same app after the layout changes (install, uninstall, pin, hide...).
  /// If the app left that row, the highlight takes the tile that took its place, or the one before it
  /// if it was last. An emptied grid sends the highlight to the dock.
  static HomePos relocate(HomePos pos, LayoutState before, LayoutState after) {
    switch (pos) {
      case ClockPos(:final returnDock):
        return ClockPos(math.min(returnDock, after.dock.length));
      case TvSettingsPos(:final returnDock):
        return TvSettingsPos(math.min(returnDock, after.dock.length));
      case DockPos(:final index):
        if (index >= before.dock.length) return DockPos(after.dock.length);
        final moved = after.dock.indexOf(before.dock[index]);
        if (moved >= 0) return DockPos(moved);
        return DockPos(after.dock.isEmpty ? 0 : math.min(index, after.dock.length - 1));
      case GridPos(:final index, :final dockIndex):
        if (index < before.order.length) {
          final moved = after.order.indexOf(before.order[index]);
          if (moved >= 0) return GridPos(moved, dockIndex: dockIndex);
        }
        if (after.order.isEmpty) return toDock(pos, after.dock.length);
        return GridPos(math.min(index, after.order.length - 1), dockIndex: dockIndex);
    }
  }

  /// Where [package] sits in [layout], or null if it is not on the home screen.
  static HomePos? positionOf(String package, LayoutState layout) {
    final inDock = layout.dock.indexOf(package);
    if (inDock >= 0) return DockPos(inDock);
    final inGrid = layout.order.indexOf(package);
    return inGrid >= 0 ? GridPos(inGrid) : null;
  }
}
