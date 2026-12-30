import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/domain/time_text.dart';

void main() {
  group('LayoutState', () {
    test('pin moves an app from the grid to the end of the dock', () {
      final layout = LayoutState(dock: ['a'], order: ['b', 'c']).pin('c');
      expect(layout.dock, ['a', 'c']);
      expect(layout.order, ['b']);
    });

    test('pin does nothing when the dock already has 8 apps', () {
      final full = LayoutState(dock: [for (var i = 0; i < 8; i++) 'p$i'], order: ['x']);
      expect(full.isDockFull, isTrue);
      expect(full.pin('x'), same(full));
    });

    test('unpin moves an app to the end of the grid', () {
      final layout = LayoutState(dock: ['a', 'b'], order: ['c']).unpin('a');
      expect(layout.dock, ['b']);
      expect(layout.order, ['c', 'a']);
    });

    test('hide takes the app off the dock or grid', () {
      final layout = LayoutState(dock: ['a'], order: ['b']).hide('a').hide('b');
      expect(layout.dock, isEmpty);
      expect(layout.order, isEmpty);
      expect(layout.hidden, ['a', 'b']);
    });

    test('JSON round trip', () {
      final layout = LayoutState(dock: ['a'], order: ['b'], hidden: ['c']);
      expect(LayoutState.fromJson(layout.toJson()), layout);
    });

    test('newer schema reads as null; wrong-typed lists read as empty', () {
      expect(
        LayoutState.fromJson({
          'schema': 2,
          'dockPackages': ['a'],
        }),
        isNull,
      );
      expect(
        LayoutState.fromJson({
          'schema': 1,
          'dockPackages': 'a',
          'order': [1, 'b'],
        }),
        LayoutState(order: ['b']),
      );
    });
  });

  test('unhide puts a hidden app back at the end of the grid', () {
    final layout = LayoutState(dock: ['d'], order: ['a', 'b'], hidden: ['h', 'x']);
    expect(layout.unhide('h'), LayoutState(dock: ['d'], order: ['a', 'b', 'h'], hidden: ['x']));
    expect(layout.unhide('a'), layout);
  });

  group('TimeText', () {
    test('12-hour clock with AM/PM', () {
      expect(TimeText.clock(DateTime(2026, 10, 20, 15, 30)), '3:30 PM');
      expect(TimeText.clock(DateTime(2026, 10, 20, 0, 5)), '12:05 AM');
      expect(TimeText.clock(DateTime(2026, 10, 20, 12)), '12:00 PM');
    });

    test('short date', () => expect(TimeText.date(DateTime(2026, 10, 20)), 'Tue, 20 Oct'));
  });
}
