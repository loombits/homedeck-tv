import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/json_file_store.dart';
import 'data/layout_store.dart';
import 'data/providers.dart';
import 'data/settings_providers.dart';
import 'data/settings_store.dart';
import 'data/weather_service.dart';
import 'features/screensaver/screensaver_sky.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Inter'], await rootBundle.loadString('assets/fonts/Inter-OFL.txt'));
  });
  // Expected to be the same folder as Android's context.filesDir, where the Kotlin screensaver reads
  // settings.json, weather_cache.json and wallpaper.jpg.
  final files = await getApplicationSupportDirectory();
  final settingsStore = SettingsStore(JsonFileStore(files, 'settings.json'));
  // Read before the first frame (one small file) so the right first screen shows at once.
  final settings = await settingsStore.load();
  runApp(
    ProviderScope(
      overrides: [
        layoutStoreProvider.overrideWithValue(LayoutStore(JsonFileStore(files, 'layout.json'))),
        settingsStoreProvider.overrideWithValue(settingsStore),
        initialSettingsProvider.overrideWithValue(settings),
        weatherServiceProvider.overrideWithValue(WeatherService(JsonFileStore(files, 'weather_cache.json'))),
      ],
      child: const HomeDeckApp(),
    ),
  );
}

/// Second entry point, started by the Shield screensaver (ClockDreamService.kt) in its own engine when
/// the background is Weather sky. `args.first` is Android's `context.filesDir`.
@pragma('vm:entry-point')
Future<void> screensaverMain(List<String> args) => runScreensaverSky(args.isEmpty ? '' : args.first);
