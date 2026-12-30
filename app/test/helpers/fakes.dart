import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/app.dart';
import 'package:homedeck/data/layout_store.dart';
import 'package:homedeck/data/settings_providers.dart';
import 'package:homedeck/data/settings_store.dart';
import 'package:homedeck/data/weather_service.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/weather_reading.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:homedeck/data/providers.dart';
import 'package:homedeck/domain/app_entry.dart';
import 'package:homedeck/domain/device_type.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/features/home/app_tile.dart';
import 'package:homedeck/features/home/clock_weather_corner.dart';
import 'package:homedeck/features/home/home_screen.dart';
import 'package:homedeck/features/home/sky/weather_sky.dart';
import 'package:homedeck/platform/launcher_channel.dart';
import 'package:homedeck/platform/package_events.dart';
import 'package:homedeck/ui/hd_theme.dart';
import 'package:homedeck/ui/tv_canvas.dart';

AppEntry app(String package, {String? label, bool isSystem = false, bool hasBanner = false}) =>
    AppEntry(packageName: package, label: label ?? package, isSystem: isSystem, hasBanner: hasBanner);

class FakeLauncherChannel implements LauncherChannel {
  FakeLauncherChannel(this.apps);

  List<AppEntry>? apps;
  Map<String, Uint8List> banners = {};
  Map<String, Uint8List> icons = {};
  final launched = <String>[];
  final uninstallRequests = <String>[];
  final bannerCalls = <String>[];
  bool launchResult = true;
  bool appInfoResult = true;
  final _home = StreamController<void>.broadcast();

  void pressHome() => _home.add(null);

  @override
  Stream<void> get homePressed => _home.stream;

  @override
  Future<List<AppEntry>?> listApps() async => apps;

  @override
  Future<Uint8List?> loadBanner(String package) async {
    bannerCalls.add(package);
    return banners[package];
  }

  @override
  Future<Uint8List?> loadIcon(String package) async => icons[package];

  @override
  Future<bool> launchApp(String package) async {
    launched.add(package);
    return launchResult;
  }

  @override
  Future<bool> openAppInfo(String package) async => appInfoResult;

  @override
  Future<bool> requestUninstall(String package) async {
    uninstallRequests.add(package);
    return true;
  }

  @override
  Future<bool> isDefaultHome() async => true;

  DeviceType device = DeviceType.other;

  @override
  Future<DeviceType> deviceType() async => device;

  bool permissionGranted = true;
  List<StorageImage> images = [];
  Map<String, Uint8List> imageBytes = {};
  int amazonHomeOpened = 0;
  CatcherStatus catcher = CatcherStatus.notSetUp;
  final catcherSwitches = <bool>[];
  ScreensaverStatus screensaver = const ScreensaverStatus();
  ScreensaverSwitch Function(bool enabled, String? previous) onSetScreensaver = (enabled, previous) =>
      const ScreensaverSwitch(ScreensaverSwitchMode.switched);
  final screensaverCalls = <(bool, String?)>[];
  int systemSettingsOpened = 0;
  bool systemSettingsResult = true;

  @override
  Future<bool> requestImagePermission() async => permissionGranted;

  @override
  Future<List<StorageImage>> listImages() async => images;

  @override
  Future<Uint8List?> readImage(String uri, {required int maxWidth, required int maxHeight}) async => imageBytes[uri];

  @override
  Future<bool> openAmazonHome() async {
    amazonHomeOpened++;
    return true;
  }

  @override
  Future<CatcherStatus> catcherStatus() async => catcher;

  @override
  Future<void> setCatcherEnabled(bool enabled) async {
    catcherSwitches.add(enabled);
    catcher = enabled ? CatcherStatus.on : CatcherStatus.off;
  }

  @override
  Future<ScreensaverStatus> screensaverStatus() async => screensaver;

  @override
  Future<ScreensaverSwitch> setScreensaverEnabled(bool enabled, {String? previous}) async {
    screensaverCalls.add((enabled, previous));
    return onSetScreensaver(enabled, previous);
  }

  @override
  Future<bool> openSystemSettings() async {
    systemSettingsOpened++;
    return systemSettingsResult;
  }
}

/// Keeps settings in memory and records saves and flushes; the wallpaper copy goes to a temp folder.
class MemorySettingsStore implements SettingsStore {
  MemorySettingsStore([AppSettings? initial]) : saved = initial ?? const AppSettings();

  AppSettings saved;
  int saves = 0;
  int flushes = 0;
  Uint8List? wallpaper;

  @override
  Duration get debounce => Duration.zero;

  @override
  File get wallpaperFile => File('${Directory.systemTemp.path}/homedeck_test_wallpaper.jpg');

  @override
  Future<AppSettings> load() async => saved;

  @override
  void save(AppSettings settings) {
    saved = settings;
    saves++;
  }

  @override
  Future<void> flush() async => flushes++;

  @override
  Future<bool> saveWallpaper(Uint8List jpeg) async {
    wallpaper = jpeg;
    return true;
  }

  @override
  Future<void> deleteWallpaper() async => wallpaper = null;
}

/// Answers from memory; no network.
class FakeWeatherService implements WeatherService {
  WeatherReading? cache;
  WeatherReading? Function(double lat, double lon, TempUnits units)? onFetch;
  List<GeoPlace> places = [];
  bool searchFails = false;
  int fetches = 0;
  final searches = <String>[];

  @override
  Future<WeatherReading?> fetch({required double lat, required double lon, required TempUnits units}) async {
    fetches++;
    final reading = onFetch?.call(lat, lon, units);
    if (reading != null) cache = reading;
    return reading;
  }

  @override
  Future<WeatherReading?> loadCache() async => cache;

  @override
  Future<List<GeoPlace>> searchCity(String name) async {
    searches.add(name);
    if (searchFails) throw const WeatherNetworkException('offline');
    return places;
  }
}

class FakePackageEvents implements PackageEvents {
  final controller = StreamController<PackageEvent>.broadcast();

  @override
  Stream<PackageEvent> get stream => controller.stream;
}

/// Keeps the layout in memory and records every save.
class MemoryLayoutStore implements LayoutStore {
  MemoryLayoutStore([LayoutState? initial]) : saved = initial ?? LayoutState();

  LayoutState saved;
  int saves = 0;
  int flushes = 0;

  @override
  Duration get debounce => Duration.zero;

  @override
  Future<LayoutState> load() async => saved;

  @override
  void save(LayoutState layout) {
    saved = layout;
    saves++;
  }

  @override
  Future<void> flush() async => flushes++;
}

/// Waits [SkyView.bakeDelay] and pumps enough frames for a sky bake (one piece per frame).
Future<void> bakeSky(WidgetTester tester) async {
  await tester.pump(SkyView.bakeDelay);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// A home screen on a 1920x1080 TV with fake platform parts.
class HomeHarness {
  HomeHarness(
    this.tester, {
    required List<AppEntry> apps,
    LayoutState? layout,
    AppSettings settings = const AppSettings(firstRunDone: true),
    DeviceType device = DeviceType.other,
  }) : channel = FakeLauncherChannel(apps)..device = device,
       store = MemoryLayoutStore(layout),
       settingsStore = MemorySettingsStore(settings),
       initialSettings = settings;

  final WidgetTester tester;
  final FakeLauncherChannel channel;
  final MemoryLayoutStore store;
  final MemorySettingsStore settingsStore;
  final AppSettings initialSettings;
  final weather = FakeWeatherService();
  final events = FakePackageEvents();
  late ProviderContainer container;

  List<Override> get overrides => [
    launcherChannelProvider.overrideWithValue(channel),
    packageEventsProvider.overrideWithValue(events),
    layoutStoreProvider.overrideWithValue(store),
    settingsStoreProvider.overrideWithValue(settingsStore),
    initialSettingsProvider.overrideWithValue(initialSettings),
    weatherServiceProvider.overrideWithValue(weather),
  ];

  AppSettings get settings => container.read(settingsProvider);

  /// The whole app (first run or home screen), as main.dart starts it.
  Future<void> pumpApp() => pump(home: null);

  Future<void> pump({Widget? home = const HomeScreen()}) async {
    PackageInfo.setMockInitialValues(
      appName: 'HomeDeck',
      packageName: 'com.loombits.homedeck',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: home == null
            ? const HomeDeckApp()
            : MaterialApp(
                theme: HdTheme.dark(),
                builder: (context, child) => TvCanvas(child: child!),
                home: home,
              ),
      ),
    );
    container = ProviderScope.containerOf(tester.element(find.byType(home == null ? HomeDeckApp : MaterialApp)));
    await settle();
  }

  /// Lets futures resolve and the 150-250 ms animations finish.
  Future<void> settle() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Waits out the weather sky's bake delay and lets its pieces bake, one per frame.
  Future<void> settleSky() => bakeSky(tester);

  Future<void> pressAll(List<LogicalKeyboardKey> keys) async {
    for (final key in keys) {
      await press(key);
    }
  }

  Future<void> press(LogicalKeyboardKey key) async {
    // The Android remote's Back key has no physical-key mapping in the simulator, so name one.
    final physical = key == LogicalKeyboardKey.goBack ? PhysicalKeyboardKey.escape : null;
    await tester.sendKeyEvent(key, platform: 'android', physicalKey: physical);
    await settle();
  }

  Future<void> longPressOk() async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select, platform: 'android');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select, platform: 'android');
    await settle();
  }

  /// Package of the highlighted tile, 'gear', 'clock', or null.
  String? get focused {
    if (tester.widget<ClockWeatherCorner>(find.byType(ClockWeatherCorner)).focused) return 'clock';
    final gear = find.byType(GearTile);
    if (gear.evaluate().isNotEmpty && tester.widget<GearTile>(gear).focused) return 'gear';
    for (final tile in tester.widgetList<AppTile>(find.byType(AppTile))) {
      if (tile.focused || tile.lifted) return tile.app.packageName;
    }
    return null;
  }

  String? get lifted {
    for (final tile in tester.widgetList<AppTile>(find.byType(AppTile))) {
      if (tile.lifted) return tile.app.packageName;
    }
    return null;
  }
}
