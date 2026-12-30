import 'dart:math' as math;

import '../../domain/layout_state.dart';
import '../home/grid_navigation.dart';

enum MoveResult { moved, blocked, dockFull }

/// Move mode: holds the lifted tile and applies arrow presses to a working copy of the layout.
/// The caller saves [layout] when the tile is dropped. The gear always stays at the end of the dock.
class MoveModeController {
  MoveModeController(this.package, this.layout);

  final String package;
  LayoutState layout;

  /// Where the lifted tile is now.
  HomePos get position => GridNavigation.positionOf(package, layout) ?? const DockPos(0);

  MoveResult move(NavDirection direction) {
    final dock = [...layout.dock];
    final order = [...layout.order];
    final inDock = dock.indexOf(package);
    final LayoutState? next = inDock >= 0
        ? _moveInDock(dock, order, inDock, direction)
        : _moveInGrid(dock, order, order.indexOf(package), direction);
    if (next == null) {
      final wantsDock = direction == NavDirection.up && inDock < 0 && GridNavigation.rowOf(order.indexOf(package)) == 0;
      return wantsDock && layout.isDockFull ? MoveResult.dockFull : MoveResult.blocked;
    }
    layout = next;
    return MoveResult.moved;
  }

  LayoutState? _moveInDock(List<String> dock, List<String> order, int i, NavDirection direction) {
    switch (direction) {
      case NavDirection.left when i > 0:
        _swap(dock, i, i - 1);
      case NavDirection.right when i < dock.length - 1:
        _swap(dock, i, i + 1);
      case NavDirection.down:
        dock.removeAt(i);
        order.insert(math.min(math.min(i, GridNavigation.columns - 1), order.length), package);
      default:
        return null;
    }
    return layout.copyWith(dock: dock, order: order);
  }

  LayoutState? _moveInGrid(List<String> dock, List<String> order, int i, NavDirection direction) {
    final column = GridNavigation.columnOf(i);
    final lastRow = GridNavigation.rowOf(order.length - 1);
    switch (direction) {
      case NavDirection.left when column > 0:
        _swap(order, i, i - 1);
      case NavDirection.right when column < GridNavigation.columns - 1 && i + 1 < order.length:
        _swap(order, i, i + 1);
      case NavDirection.up when i >= GridNavigation.columns:
        _swap(order, i, i - GridNavigation.columns);
      case NavDirection.up when !layout.isDockFull:
        order.removeAt(i);
        dock.insert(math.min(column, dock.length), package);
      case NavDirection.down when i + GridNavigation.columns < order.length:
        _swap(order, i, i + GridNavigation.columns);
      case NavDirection.down when GridNavigation.rowOf(i) < lastRow:
        // The row below is shorter than this column: go to its end.
        order
          ..removeAt(i)
          ..add(package);
      default:
        return null;
    }
    return layout.copyWith(dock: dock, order: order);
  }

  static void _swap(List<String> list, int a, int b) {
    final t = list[a];
    list[a] = list[b];
    list[b] = t;
  }
}
