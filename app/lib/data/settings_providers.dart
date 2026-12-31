import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_settings.dart';
import '../domain/home_theme.dart';
import '../domain/motion_effects.dart';
import '../domain/weather_reading.dart';
import 'providers.dart';
import 'settings_store.dart';
import 'weather_service.dart';

/// Needs the app's files folder, so `main.dart` (and tests) override it.
final settingsStoreProvider = Provider<SettingsStore>((ref) => throw UnimplementedError('Override in main()'));

/// Needs the app's files folder, so `main.dart` (and tests) override it.
final weatherServiceProvider = Provider<WeatherService>((ref) => throw UnimplementedError('Override in main()'));

/// The settings read before the first frame (main.dart loads `settings.json` before `runApp`, so the
/// first screen is already the right one).
final initialSettingsProvider = Provider<AppSettings>((ref) => const AppSettings());

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

/// Full or Reduced, after applying the TV's default.
final motionModeProvider = Provider<MotionMode>(
  (ref) => MotionEffects.modeFor(ref.watch(settingsProvider.select((s) => s.motion)), ref.watch(deviceProvider).value),
);

final motionEffectsProvider = Provider<MotionEffects>((ref) => MotionEffects.of(ref.watch(motionModeProvider)));

/// The home screen's sky now: from Settings → Theme and the clock, so Auto changes at midnight on
/// 1 December and 1 February without a restart.
final homeThemeProvider = Provider<HomeTheme>((ref) {
  final choice = ref.watch(settingsProvider.select((s) => s.theme));
  if (choice != ThemeChoice.auto) return HomeTheme.of(choice, DateTime.now());
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  return HomeTheme.of(choice, now);
});

final weatherProvider = NotifierProvider<WeatherNotifier, WeatherState>(WeatherNotifier.new);

/// Every change takes effect at once and is saved (debounced) through [SettingsStore].
class SettingsNotifier extends Notifier<AppSettings> {
  SettingsStore get _store => ref.read(settingsStoreProvider);

  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  void update(AppSettings Function(AppSettings) change) {
    final next = change(state);
    if (next == state) return;
    state = next;
    _store.save(next);
  }

  Future<void> useBuiltInWallpaper(String id) async {
    final wasFile = state.wallpaper is FileWallpaper;
    update((s) => s.copyWith(wallpaper: BuiltInWallpaper(id)));
    if (wasFile) await _store.deleteWallpaper();
  }

  /// Copies a picked picture (JPEG, already shrunk to screen size) and shows it. False if it could not
  /// be saved; the wallpaper then stays as it was.
  Future<bool> useWallpaperPicture(Uint8List jpeg) async {
    if (!await _store.saveWallpaper(jpeg)) return false;
    // The file keeps its name, so drop the decoded copy of the old picture.
    PaintingBinding.instance.imageCache.evict(FileImage(_store.wallpaperFile));
    final current = state.wallpaper;
    final revision = current is FileWallpaper ? current.revision + 1 : 1;
    update((s) => s.copyWith(wallpaper: FileWallpaper(SettingsStore.wallpaperName, revision: revision)));
    return true;
  }
}

/// The last weather reading that matches the current city and units, and whether the last fetch failed.
class WeatherState {
  const WeatherState({this.reading, this.lastFetchFailed = false});

  final WeatherReading? reading;
  final bool lastFetchFailed;

  /// The "updated 3:30 PM" line shows when the last fetch failed or the reading is over an hour old.
  bool isStale(DateTime now) {
    final reading = this.reading;
    return reading != null && (lastFetchFailed || now.difference(reading.fetchedAt) > WeatherNotifier.staleAfter);
  }
}

/// Loads the cache on start and fetches only when asked ([refreshIfStale]: home screen shown, every 30
/// minutes while it stays visible) or when the city or units change. Nothing runs in the background.
class WeatherNotifier extends Notifier<WeatherState> {
  static const refreshEvery = Duration(minutes: 30);
  static const staleAfter = Duration(minutes: 60);

  /// A reading this close to [refreshEvery] already counts as due: its `fetchedAt` is stamped after the
  /// round-trip, so without it the 30-minute timer would find it 29.9 minutes old and skip a turn.
  static const refreshTolerance = Duration(minutes: 1);

  WeatherService get _service => ref.read(weatherServiceProvider);
  bool _fetching = false;

  @override
  WeatherState build() {
    ref.listen(settingsProvider.select((s) => (s.weatherLat, s.weatherLon, s.units, s.weatherOn)), (before, after) {
      if (before == after) return;
      final reading = state.reading;
      if (reading != null && !reading.matches(ref.read(settingsProvider))) state = const WeatherState();
      unawaited(refreshIfStale());
    });
    unawaited(_loadCache());
    return const WeatherState();
  }

  Future<void> _loadCache() async {
    final cached = await _service.loadCache();
    if (!ref.mounted || cached == null || state.reading != null) return;
    if (cached.matches(ref.read(settingsProvider))) state = WeatherState(reading: cached);
  }

  /// Fetches if weather is on and there is no matching reading younger than 29 minutes (30 less the tolerance).
  Future<void> refreshIfStale({DateTime? now}) async {
    final settings = ref.read(settingsProvider);
    if (!settings.showWeather || _fetching) return;
    final reading = state.reading;
    final age = reading == null ? null : (now ?? DateTime.now()).difference(reading.fetchedAt);
    final stillFresh = reading != null && reading.matches(settings) && age! < refreshEvery - refreshTolerance;
    if (stillFresh && !state.lastFetchFailed) return;
    _fetching = true;
    WeatherReading? fresh;
    try {
      fresh = await _service.fetch(lat: settings.weatherLat!, lon: settings.weatherLon!, units: settings.units);
    } finally {
      _fetching = false;
    }
    if (!ref.mounted) return;
    if (fresh == null) {
      // A failed fetch keeps the earlier reading (shown with its "updated" time).
      state = WeatherState(reading: state.reading, lastFetchFailed: true);
    } else if (fresh.matches(ref.read(settingsProvider))) {
      state = WeatherState(reading: fresh);
    } else {
      // The city or units changed while fetching: fetch again for the new ones.
      await refreshIfStale(now: now);
    }
  }
}
