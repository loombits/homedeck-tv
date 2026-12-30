import 'package:flutter/widgets.dart';

import '../domain/motion_effects.dart';

/// Hands the current [MotionEffects] down to tiles and other leaf widgets that have no provider access
/// (they are also used in previews). Without a scope, everything behaves as Reduced.
class MotionScope extends InheritedWidget {
  const MotionScope({super.key, required this.effects, this.glideDrawsOutline = false, required super.child});

  final MotionEffects effects;

  /// True inside the home rows while the gliding frame draws the focus outline, so tiles skip their own.
  final bool glideDrawsOutline;

  static MotionScope? _of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MotionScope>();

  static MotionEffects effectsOf(BuildContext context) => _of(context)?.effects ?? MotionEffects.reduced;

  static bool glideDrawsOutlineOf(BuildContext context) => _of(context)?.glideDrawsOutline ?? false;

  @override
  bool updateShouldNotify(MotionScope oldWidget) =>
      oldWidget.effects != effects || oldWidget.glideDrawsOutline != glideDrawsOutline;
}
