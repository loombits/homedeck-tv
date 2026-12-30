import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/layout_state.dart';
import 'json_file_store.dart';

/// `layout.json` ↔ [LayoutState]. Broken or newer files load as the default (empty) layout.
/// Saves are debounced by 300 ms so a burst of changes writes once.
class LayoutStore {
  LayoutStore(this._file, {this.debounce = const Duration(milliseconds: 300)});

  final JsonFileStore _file;
  final Duration debounce;
  Timer? _timer;
  LayoutState? _pending;

  Future<LayoutState> load() async {
    final json = await _file.read();
    return (json == null ? null : LayoutState.fromJson(json)) ?? LayoutState();
  }

  void save(LayoutState layout) {
    _pending = layout;
    _timer?.cancel();
    _timer = Timer(debounce, flush);
  }

  /// Writes any pending layout now.
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    final layout = _pending;
    _pending = null;
    if (layout == null) return;
    try {
      await _file.write(layout.toJson());
    } on Object catch (e) {
      debugPrint('LayoutStore: save failed: $e');
    }
  }
}
