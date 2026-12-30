import 'app_settings.dart';
import 'device_type.dart';

/// Which visual effects run (design/design-guidelines.md). Reduced keeps only the focus
/// scale and the glow colour change, which are not listed here because they always run.
class MotionEffects {
  const MotionEffects._({required this.glide, required this.sheen, required this.entrance, required this.clockFade});

  static const full = MotionEffects._(glide: true, sheen: true, entrance: true, clockFade: true);
  static const reduced = MotionEffects._(glide: false, sheen: false, entrance: false, clockFade: false);

  /// One white-edged frame slides between tiles instead of each tile drawing its own outline.
  final bool glide;

  /// A light sweep crosses a tile once when it is highlighted.
  final bool sheen;

  /// Shelf, dock and grid fade and rise in on start and on return to Home.
  final bool entrance;

  /// The clock text cross-fades each minute.
  final bool clockFade;

  /// The mode the TV uses when the user has not picked one: Full on every TV since 1.1.1 (the owner wanted the
  /// moving sky on the Fire TV too; slow frames still step the sky down to the light tier, then a still).
  static MotionMode defaultMode(DeviceType device) => MotionMode.full;

  /// The user's choice, or the TV's default. While the TV type is still unknown, Reduced.
  static MotionMode modeFor(MotionMode? chosen, DeviceType? device) =>
      chosen ?? (device == null ? MotionMode.reduced : defaultMode(device));

  static MotionEffects of(MotionMode mode) => mode == MotionMode.full ? full : reduced;
}
