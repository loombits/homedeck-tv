import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/data/json_file_store.dart';
import 'package:homedeck/data/layout_store.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  late File file;
  late LayoutStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('homedeck_test');
    file = File(p.join(dir.path, 'layout.json'));
    store = LayoutStore(JsonFileStore(dir, 'layout.json'), debounce: const Duration(milliseconds: 10));
  });

  tearDown(() => dir.delete(recursive: true));

  test('missing file loads the default layout', () async {
    expect(await store.load(), LayoutState());
  });

  test('corrupt JSON loads the default layout', () async {
    await file.writeAsString('{"schema": 1, "dockPackages": [');
    expect(await store.load(), LayoutState());
  });

  test('JSON that is not an object loads the default layout', () async {
    await file.writeAsString('[1, 2, 3]');
    expect(await store.load(), LayoutState());
  });

  test('a higher schema loads the default layout', () async {
    await file.writeAsString('{"schema": 99, "dockPackages": ["a"]}');
    expect(await store.load(), LayoutState());
  });

  test('a leftover .tmp file is removed on load', () async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString('half a file');
    await store.load();
    expect(await temp.exists(), isFalse);
  });

  test('save writes through a temp file and loads back, unknown keys ignored', () async {
    final layout = LayoutState(dock: ['a'], order: ['b'], hidden: ['c']);
    store.save(layout);
    await store.flush();
    expect(await File('${file.path}.tmp').exists(), isFalse);
    expect(await store.load(), layout);

    await file.writeAsString('{"schema": 1, "order": ["b"], "future": true}');
    expect(await store.load(), LayoutState(order: ['b']));
  });

  test('a burst of saves writes once, with the last layout', () async {
    store
      ..save(LayoutState(order: ['1']))
      ..save(LayoutState(order: ['2']))
      ..save(LayoutState(order: ['3']));
    expect(await file.exists(), isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await store.load(), LayoutState(order: ['3']));
  });
}
