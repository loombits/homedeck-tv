import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Reads and writes one JSON file in HomeDeck's private folder.
/// Writes are atomic (write `<name>.tmp`, flush, rename over the old file), so a power cut leaves
/// either the old or the new file. Writes run one after another (they share the `.tmp` file); a failed
/// write is reported to its caller and does not stop later ones. Reads are tolerant: missing,
/// unreadable or non-object JSON gives null.
class JsonFileStore {
  JsonFileStore(Directory directory, String name)
    : file = File(p.join(directory.path, name)),
      _temp = File(p.join(directory.path, '$name.tmp'));

  final File file;
  final File _temp;

  /// The last queued write; completes (never with an error) when that write is done.
  Future<void> _lastWrite = Future<void>.value();

  /// Also removes a `.tmp` file left behind by an interrupted write.
  Future<Map<String, Object?>?> read() async {
    try {
      if (await _temp.exists()) await _temp.delete();
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      return decoded is Map<String, Object?> ? decoded : null;
    } on Object catch (e) {
      debugPrint('JsonFileStore: could not read ${file.path}: $e');
      return null;
    }
  }

  Future<void> write(Map<String, Object?> json) {
    final text = jsonEncode(json);
    final done = _lastWrite.then((_) => _writeNow(text));
    _lastWrite = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  Future<void> _writeNow(String text) async {
    await file.parent.create(recursive: true);
    await _temp.writeAsString(text, flush: true);
    await _temp.rename(file.path);
  }
}
