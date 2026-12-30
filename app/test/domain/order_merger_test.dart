import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/domain/order_merger.dart';

import '../helpers/fakes.dart';

void main() {
  const self = 'com.loombits.homedeck';
  LayoutState merge(LayoutState saved, List<String> installed, {Map<String, String> labels = const {}}) =>
      OrderMerger.merge(saved, [for (final p in installed) app(p, label: labels[p])], selfPackage: self);

  test('keeps the saved order of dock, grid and hidden', () {
    final saved = LayoutState(dock: ['b', 'a'], order: ['d', 'c'], hidden: ['e']);
    expect(merge(saved, ['a', 'b', 'c', 'd', 'e']), saved);
  });

  test('first start lists every app alphabetically by label in the grid', () {
    final result = merge(LayoutState(), ['p1', 'p2', 'p3'], labels: {'p1': 'YouTube', 'p2': 'kodi', 'p3': 'Netflix'});
    expect(result.dock, isEmpty);
    expect(result.order, ['p2', 'p3', 'p1']);
  });

  test('appends new apps to the end of the grid, alphabetical among themselves', () {
    final saved = LayoutState(dock: ['a'], order: ['z']);
    final result = merge(saved, ['a', 'z', 'n', 'm'], labels: {'n': 'Beta', 'm': 'Alpha'});
    expect(result.order, ['z', 'm', 'n']);
    expect(result.dock, ['a']);
  });

  test('drops uninstalled apps from dock, grid and hidden', () {
    final saved = LayoutState(dock: ['a', 'gone1'], order: ['gone2', 'b'], hidden: ['gone3', 'c']);
    expect(merge(saved, ['a', 'b', 'c']), LayoutState(dock: ['a'], order: ['b'], hidden: ['c']));
  });

  test('never lists HomeDeck itself', () {
    final result = merge(LayoutState(dock: [self]), [self, 'a']);
    expect(result.dock, isEmpty);
    expect(result.order, ['a']);
  });

  test('a package in two lists is kept in the first only', () {
    final saved = LayoutState(dock: ['a'], order: ['a', 'b', 'b'], hidden: ['b', 'c']);
    expect(merge(saved, ['a', 'b', 'c']), LayoutState(dock: ['a'], order: ['b'], hidden: ['c']));
  });

  test('trims a dock longer than 8 and sends the rest to the grid end', () {
    final packages = [for (var i = 0; i < 10; i++) 'p$i'];
    final result = merge(LayoutState(dock: packages), packages);
    expect(result.dock, packages.take(8));
    expect(result.order, ['p8', 'p9']);
  });
}
