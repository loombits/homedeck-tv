
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/data/apps_repository.dart';
import 'package:homedeck/data/lru_cache.dart';
import 'package:homedeck/domain/layout_state.dart';

import '../domain/banner_shape_test.dart' show pngHeader;
import '../helpers/fakes.dart';

void main() {
  group('AppsRepository', () {
    test('load merges installed apps with the saved layout and drops HomeDeck', () async {
      final channel = FakeLauncherChannel([app('a'), app('b'), app('c'), app(homeDeckPackage)]);
      final snapshot = await AppsRepository(channel).load(LayoutState(dock: ['b'], order: ['gone', 'c']));
      expect(snapshot!.apps.keys, ['a', 'b', 'c']);
      expect(snapshot.layout, LayoutState(dock: ['b'], order: ['c', 'a']));
    });

    test('load returns null when the app list cannot be read', () async {
      expect(await AppsRepository(FakeLauncherChannel(null)).load(LayoutState()), isNull);
    });

    test('a wide banner is used; a square one falls back to the icon', () async {
      final channel = FakeLauncherChannel([])
        ..banners = {'wide': pngHeader(640, 360), 'square': pngHeader(192, 192)}
        ..icons = {'square': pngHeader(192, 192)};
      final repo = AppsRepository(channel);
      expect((await repo.art(app('wide', hasBanner: true)))!.wide, isTrue);
      final square = await repo.art(app('square', hasBanner: true));
      expect(square!.wide, isFalse);
      expect(square.bytes, same(channel.icons['square']));
    });

    test('pictures are cached until the package is evicted', () async {
      final channel = FakeLauncherChannel([])..banners = {'a': pngHeader(640, 360)};
      final repo = AppsRepository(channel);
      final entry = app('a', hasBanner: true);
      final first = await repo.art(entry);
      expect(await repo.art(entry), same(first));
      expect(channel.bannerCalls, ['a']);
      repo.evict('a');
      await repo.art(entry);
      expect(channel.bannerCalls, ['a', 'a']);
    });
  });

  test('LruCache drops the least recently used entry', () {
    final cache = LruCache<String, int>(2)
      ..['a'] = 1
      ..['b'] = 2;
    expect(cache['a'], 1); // a is now newest
    cache['c'] = 3;
    expect(cache['b'], isNull);
    expect(cache['a'], 1);
    expect(cache['c'], 3);
  });
}
