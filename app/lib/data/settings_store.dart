import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../domain/app_settings.dart';
import 'json_file_store.dart';

/// `settings.json` ↔ [AppSettings], plus the copied wallpaper picture next to it. Broken or newer files
/// load as the defaults. Saves are debounced briefly (a held Left/Right on the dim slider writes once)
/// and [flush] writes at once; the app flushes when it is paused or closed.
class SettingsStore {
  SettingsStore(this._file, {this.debounce = const Duration(milliseconds: 200)});

  static const wallpaperName = 'wallpaper.jpg';

  final JsonFileStore _file;
  final Duration debounce;
  Timer? _timer;
  AppSettings? _pending;

  /// The picked wallpaper's copy in the app's private folder.
  File get wallpaperFile => File(p.join(_file.file.parent.path, wallpaperName));

  Future<AppSettings> load() async {
    final json = await _file.read();
    return (json == null ? null : AppSettings.fromJson(json)) ?? const AppSettings();
  }

  void save(AppSettings settings) {
    _pending = settings;
    _timer?.cancel();
    _timer = Timer(debounce, flush);
  }

  /// Writes any pending settings now.
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    final settings = _pending;
    _pending = null;
    if (settings == null) return;
    try {
      await _file.write(settings.toJson());
    } on Object catch (e) {
      debugPrint('SettingsStore: save failed: $e');
    }
  }

  /// Replaces the wallpaper copy (temp file, then rename). False if the bytes are not a JPEG or the
  /// write failed; the old picture then stays.
  Future<bool> saveWallpaper(Uint8List jpeg) async {
    if (jpeg.length < 4 || jpeg[0] != 0xFF || jpeg[1] != 0xD8) return false;
    final target = wallpaperFile;
    final temp = File('${target.path}.tmp');
    try {
      await target.parent.create(recursive: true);
      await temp.writeAsBytes(jpeg, flush: true);
      await temp.rename(target.path);
      return true;
    } on Object catch (e) {
      debugPrint('SettingsStore: wallpaper copy failed: $e');
      return false;
    }
  }

  /// Choosing a built-in wallpaper deletes the copy.
  Future<void> deleteWallpaper() async {
    try {
      if (await wallpaperFile.exists()) await wallpaperFile.delete();
    } on Object catch (e) {
      debugPrint('SettingsStore: could not delete the wallpaper copy: $e');
    }
  }
}
