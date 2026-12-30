import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/features/app_menu/move_mode_controller.dart';
import 'package:homedeck/features/home/grid_navigation.dart';

void main() {
  HomePos? go(HomePos pos, NavDirection d, {int dock = 3, int grid = 12}) =>
      GridNavigation.next(pos, d, dockCount: dock, gridCount: grid);

  group('GridNavigation', () {
    test('start: first dock tile, else first grid tile, else the gear', () {
      expect(GridNavigation.start(LayoutState(dock: ['a'], order: ['b'])), const DockPos(0));
      expect(GridNavigation.start(LayoutState(order: ['b'])), const GridPos(0));
      expect(GridNavigation.start(LayoutState()), const DockPos(0));
    });

    test('dock: left/right stop at the ends; the gear is the last stop', () {
      expect(go(const DockPos(0), NavDirection.left), isNull);
      expect(go(const DockPos(2), NavDirection.right), const DockPos(3)); // gear
      expect(go(const DockPos(3), NavDirection.right), isNull);
    });

    test('dock: up goes to the clock, which returns to the same tile', () {
      expect(go(const DockPos(2), NavDirection.up), const ClockPos(2));
      expect(go(const ClockPos(2), NavDirection.down), const DockPos(2));
      expect(go(const ClockPos(2), NavDirection.left), const TvSettingsPos(2));
    });

    test('dock: down opens the grid in the matching column, clamped', () {
      expect(go(const DockPos(1), NavDirection.down), const GridPos(1, dockIndex: 1));
      expect(go(const DockPos(7), NavDirection.down, dock: 8), const GridPos(4, dockIndex: 7));
      expect(go(const DockPos(3), NavDirection.down, grid: 2), const GridPos(1, dockIndex: 3));
      expect(go(const DockPos(0), NavDirection.down, grid: 0), isNull);
    });

    test('grid: edges do not wrap', () {
      expect(go(const GridPos(5), NavDirection.left), isNull);
      expect(go(const GridPos(4), NavDirection.right), isNull);
      expect(go(const GridPos(11), NavDirection.right), isNull); // last tile
      expect(go(const GridPos(6), NavDirection.down), const GridPos(11));
      expect(go(const GridPos(11), NavDirection.down), isNull);
    });

    test('grid: down into a shorter last row goes to its last tile', () {
      expect(go(const GridPos(8), NavDirection.down), const GridPos(11));
    });

    test('grid: up from the top row returns to the dock tile it came from', () {
      expect(go(const GridPos(4, dockIndex: 7), NavDirection.up, dock: 8), const DockPos(7, gridColumn: 4));
      expect(go(const GridPos(9, dockIndex: 7), NavDirection.up, dock: 8), const GridPos(4, dockIndex: 7));
    });

    test('grid: up after moving sideways goes to the dock tile above that column, or the gear', () {
      expect(go(const GridPos(2), NavDirection.up, dock: 8), const DockPos(2, gridColumn: 2));
      expect(go(const GridPos(4), NavDirection.up, dock: 1), const DockPos(1, gridColumn: 4)); // gear
    });

    test('dock: down after coming up returns to the remembered grid column', () {
      expect(go(const DockPos(1, gridColumn: 4), NavDirection.down, dock: 1), const GridPos(4, dockIndex: 1));
    });

    test('relocate keeps the same app, or the tile that took its place', () {
      final before = LayoutState(dock: ['a', 'b', 'c'], order: ['x', 'y']);
      expect(
        GridNavigation.relocate(const DockPos(1), before, LayoutState(dock: ['z', 'a', 'b', 'c'])),
        const DockPos(2),
      );
      expect(GridNavigation.relocate(const DockPos(1), before, LayoutState(dock: ['a', 'c'])), const DockPos(1));
      expect(GridNavigation.relocate(const DockPos(2), before, LayoutState(dock: ['a', 'b'])), const DockPos(1));
      expect(GridNavigation.relocate(const DockPos(3), before, LayoutState(dock: ['a'])), const DockPos(1)); // gear
      expect(GridNavigation.relocate(const DockPos(0), before, LayoutState()), const DockPos(0));
    });

    test('relocate from an emptied grid goes to the dock', () {
      final before = LayoutState(dock: ['a'], order: ['x']);
      expect(
        GridNavigation.relocate(const GridPos(0), before, LayoutState(dock: ['a'])),
        const DockPos(0, gridColumn: 0),
      );
    });
  });

  group('MoveModeController', () {
    test('left/right swap within the dock, never past the gear', () {
      final move = MoveModeController('b', LayoutState(dock: ['a', 'b', 'c']));
      expect(move.move(NavDirection.right), MoveResult.moved);
      expect(move.layout.dock, ['a', 'c', 'b']);
      expect(move.move(NavDirection.right), MoveResult.blocked);
      expect(move.move(NavDirection.up), MoveResult.blocked);
    });

    test('down from the dock moves into the top row of the grid', () {
      final move = MoveModeController('b', LayoutState(dock: ['a', 'b'], order: ['x', 'y', 'z']));
      move.move(NavDirection.down);
      expect(move.layout.dock, ['a']);
      expect(move.layout.order, ['x', 'b', 'y', 'z']);
      expect(move.position, const GridPos(1));
    });

    test('up and down in the grid swap rows in the same column', () {
      final order = [for (var i = 0; i < 8; i++) 'p$i'];
      final move = MoveModeController('p1', LayoutState(order: order));
      move.move(NavDirection.down);
      expect(move.position, const GridPos(6));
      expect(move.layout.order[1], 'p6');
      move.move(NavDirection.up);
      expect(move.layout.order, order);
    });

    test('down into a shorter last row goes to its end', () {
      final move = MoveModeController('p3', LayoutState(order: [for (var i = 0; i < 7; i++) 'p$i']));
      move.move(NavDirection.down);
      expect(move.position, const GridPos(6));
    });

    test('up from the top row moves into the dock, unless it is full', () {
      final move = MoveModeController('x', LayoutState(dock: ['a'], order: ['y', 'x']));
      move.move(NavDirection.up);
      expect(move.layout.dock, ['a', 'x']);

      final full = MoveModeController('x', LayoutState(dock: [for (var i = 0; i < 8; i++) 'p$i'], order: ['x']));
      expect(full.move(NavDirection.up), MoveResult.dockFull);
      expect(full.layout.order, ['x']);
    });
  });
}
