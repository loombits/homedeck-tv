import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../data/providers.dart';
import '../../domain/app_settings.dart';
import '../../domain/device_type.dart';
import '../../domain/home_theme.dart';
import '../../domain/motion_effects.dart';
import '../../domain/sky_scene.dart';
import '../../domain/weather_reading.dart';
import '../home/christmas/christmas_sky.dart';
import '../home/sky/sky_specs.dart';
import '../home/sky/weather_sky.dart';

/// The Shield screensaver's moving sky (Settings → Screensaver: Animation). Runs in its
/// own small Flutter engine that `ClockDreamService` starts under its native clock block
/// (design/technical/screensaver.md); [filesDir] is Android's `context.filesDir`, passed in by Kotlin so
/// no plugin is needed. Reads `settings.json` and the saved weather once and never fetches, like the
/// native clock.
Future<void> runScreensaverSky(String filesDir) async {
  WidgetsFlutterBinding.ensureInitialized();
  final (settings, reading) = await loadScreensaverData(Directory(filesDir));
  runApp(
    ProviderScope(
      child: ScreensaverSky(
        reading: reading,
        motion: MotionEffects.modeFor(settings.motion, DeviceType.shield),
        theme: settings.theme,
      ),
    ),
  );
}

/// The settings and the saved weather reading (only if weather is on and it matches the city and
/// units). Read-only: unlike `JsonFileStore.read` it never deletes a `.tmp` file, because HomeDeck
/// may be saving its settings at the moment the screensaver starts. Any problem gives the defaults.
@visibleForTesting
Future<(AppSettings, WeatherReading?)> loadScreensaverData(Directory dir) async {
  final json = await _read(File(p.join(dir.path, 'settings.json')));
  final settings = (json == null ? null : AppSettings.fromJson(json)) ?? const AppSettings();
  if (!settings.showWeather) return (settings, null);
  final cache = await _read(File(p.join(dir.path, 'weather_cache.json')));
  final reading = cache == null ? null : WeatherReading.fromJson(cache);
  return (settings, reading != null && reading.matches(settings) ? reading : null);
}

Future<Map<String, Object?>?> _read(File file) async {
  try {
    if (!await file.exists() || await file.length() > _maxJson) return null;
    final decoded = jsonDecode(await file.readAsString());
    return decoded is Map<String, Object?> ? decoded : null;
  } on Object catch (e) {
    debugPrint('HomeDeck screensaver: could not read ${file.path}: $e');
    return null;
  }
}

/// Same 64 KB cap as the Kotlin side (SharedFiles).
const _maxJson = 64 * 1024;

/// The home screen's sky full screen at the full tier, without the home shade or any tiles: the
/// original [SkyView] or, when Settings → Theme gives Christmas at this moment (Auto in December and January),
/// [ChristmasView]. The scene follows the clock (sunrise, sunset, night) with the saved [reading].
/// Moves unless Motion effects is Reduced or the system turns animations off (then a still frame).
class ScreensaverSky extends ConsumerWidget {
  const ScreensaverSky({super.key, this.reading, this.motion = MotionMode.full, this.theme = ThemeChoice.auto});

  final WeatherReading? reading;
  final MotionMode motion;
  final ThemeChoice theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final scene = SkyScene.of(reading, now);
    final animate = motion == MotionMode.full && !MediaQuery.disableAnimationsOf(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF000000),
        // The original scene's land ends at nearBottom (Home's tiles cover the rest), so grow it from the top
        // until the land reaches the bottom edge; the sides are cropped.
        // The village picture already fills the screen, so Christmas is drawn as it is.
        child: switch (HomeTheme.of(theme, now)) {
          HomeTheme.christmas => ChristmasView(
            scene: scene,
            animate: animate,
            tier: SkyTier.full,
            shade: false,
            fullScreen: true,
          ),
          HomeTheme.original => ClipRect(
            child: Transform.scale(
              scale: SkyGeometry.height / SkyGeometry.nearBottom,
              alignment: Alignment.topCenter,
              child: SkyView(scene: scene, animate: animate, tier: SkyTier.full, shade: false),
            ),
          ),
        },
      ),
    );
  }
}
