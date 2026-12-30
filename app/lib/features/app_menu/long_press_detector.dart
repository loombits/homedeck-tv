import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../ui/hd_tokens.dart';

/// Turns the OK key into a press (released before 0.6 s) or a long-press (held 0.6 s, or the first
/// key-repeat, whichever comes first — Android only repeats a key once it is being held, and some
/// remotes release before 0.6 s). Later key-repeat events are swallowed. A key-up without a matching key-down (for example the release of
/// the press that opened a menu) does nothing.
class LongPressDetector {
  LongPressDetector({required this.onPress, required this.onLongPress, this.duration = HdTokens.longPress});

  final VoidCallback onPress;
  final VoidCallback onLongPress;
  final Duration duration;
  Timer? _timer;

  static final okKeys = {
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.gameButtonA,
  };

  static bool isOk(LogicalKeyboardKey key) => okKeys.contains(key);

  /// Call for OK key events only.
  KeyEventResult handle(KeyEvent event) {
    switch (event) {
      case KeyDownEvent():
        _timer?.cancel();
        _timer = Timer(duration, () {
          _timer = null;
          onLongPress();
        });
      case KeyUpEvent():
        final wasShortPress = _timer != null;
        cancel();
        if (wasShortPress) onPress();
      case KeyRepeatEvent():
        if (_timer != null) {
          cancel();
          onLongPress();
        }
    }
    return KeyEventResult.handled;
  }

  /// Forgets a press in progress (Home pressed, screen closing).
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }
}
