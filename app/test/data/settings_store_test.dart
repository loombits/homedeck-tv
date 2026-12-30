import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/data/json_file_store.dart';
import 'package:homedeck/data/settings_store.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  late File file;
  late SettingsStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('homedeck_settings');
    file = File(p.join(dir.path, 'settings.json'));
    store = SettingsStore(JsonFileStore(dir, 'settings.json'), debounce: const Duration(milliseconds: 10));
  });

  tearDown(() => dir.delete(recursive: true));

  test('missing, corrupt or newer files load the defaults', () async {
    expect(await store.load(), const AppSettings());
    await file.writeAsString('{"schema": 1, "dim": ');
    expect(await store.load(), const AppSettings());
    await file.writeAsString('{"schema": 9, "dim": 10}');
    expect(await store.load(), const AppSettings());
  });

  test('overlapping writes run one after another and the last one wins', () async {
    final raw = JsonFileStore(dir, 'layout.json');
    final first = raw.write({'n': 1, 'pad': List.filled(20000, 'x').join()});
    final second = raw.write({'n': 2});
    await Future.wait([first, second]);
    final json = jsonDecode(await File(p.join(dir.path, 'layout.json')).readAsString()) as Map<String, Object?>;
    expect(json['n'], 2);
    expect(File(p.join(dir.path, 'layout.json.tmp')).existsSync(), isFalse);
  });

  test('a failed write does not stop the next one', () async {
    final blocker = File(p.join(dir.path, 'sub'));
    await blocker.writeAsString('a file where the folder should be');
    final raw = JsonFileStore(Directory(p.join(dir.path, 'sub')), 'x.json');
    final failing = raw.write({'n': 1});
    await expectLater(failing, throwsA(isA<FileSystemException>()));
    await blocker.delete();
    await raw.write({'n': 2});
    expect((await raw.read())!['n'], 2);
  });

  test('save is debounced and written atomically with a schema number', () async {
    store.save(const AppSettings().copyWith(dim: 10));
    store.save(const AppSettings().copyWith(dim: 20));
    expect(await file.exists(), isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final json = jsonDecode(await file.readAsString()) as Map<String, Object?>;
    expect(json['schema'], 1);
    expect(json['dim'], 20);
    expect(File('${file.path}.tmp').existsSync(), isFalse);
    expect((await store.load()).dim, 20);
  });

  test('flush writes a pending change at once', () async {
    store.save(const AppSettings().copyWith(showDate: false));
    await store.flush();
    expect((await store.load()).showDate, isFalse);
  });

  test('a leftover .tmp file is removed on load', () async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString('half');
    await store.load();
    expect(temp.existsSync(), isFalse);
  });

  test('wallpaper copy accepts only JPEG and can be deleted', () async {
    expect(await store.saveWallpaper(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])), isFalse);
    expect(store.wallpaperFile.existsSync(), isFalse);
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
    expect(await store.saveWallpaper(jpeg), isTrue);
    expect(store.wallpaperFile.readAsBytesSync(), jpeg);
    expect(p.basename(store.wallpaperFile.path), 'wallpaper.jpg');
    await store.deleteWallpaper();
    expect(store.wallpaperFile.existsSync(), isFalse);
  });
}
