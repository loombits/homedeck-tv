# Architecture

[Back to index](../technical.md)

![Architecture overview](../diagrams/architecture.png)


## Layers

| Layer | Folder | Job | May call |
|---|---|---|---|
| Screens and widgets | `lib/features/*` | Draw screens, handle remote keys | Providers in `data/`, pure code in `domain/` |
| Data | `lib/data/` | Repositories and stores: apps, layout, settings, weather, colours | `platform/`, `domain/`, files, `http` |
| Domain | `lib/domain/` | Plain models and pure functions, no Flutter or I/O | Nothing |
| Platform bridge | `lib/platform/` | Typed wrappers round the two channels | Kotlin through channels |
| Kotlin | `android/app/src/main/kotlin/com/loombits/homedeck/` | Android-only jobs | Android APIs |

## Folder layout

```
lib/
  main.dart
  app.dart                      HomeDeckApp
  features/
    home/                       HomeScreen, TopShelf, DockRow, AppGrid, AppTile, ClockWeatherCorner, GridNavigation
      sky/                      WeatherSky, SkyPainter, SkyBaker, SkyAssets, SkyMotion, sky specs (1.1.0)
    app_menu/                   AppOptionsMenu, MoveModeController
    settings/                   SettingsScreen, WallpaperScreen, StoragePicker, WeatherSettings,
                                ClockSettings, ScreensaverSettings, HiddenAppsScreen, HomeSetupScreen, AboutScreen
    first_run/                  FirstRunFlow and its pages
    screensaver/                ScreensaverSky: Shield screensaver's Weather sky engine (1.2.0)
  data/                         AppsRepository, LayoutStore, SettingsStore, WeatherService, JsonFileStore
  domain/                       AppEntry, LayoutState, OrderMerger, BannerShape, AppSettings, WeatherReading, SkyScene, TimeText
  platform/                     LauncherChannel, PackageEvents
android/app/src/main/
  AndroidManifest.xml
  kotlin/com/loombits/homedeck/     MainActivity, LauncherChannelHandler, PackageChangeReceiver,
                                HomeCatcherService, CatcherPrefs, CatcherGate,
                                ClockDreamService, ClockDreamView, DreamBackground, DriftPlanner, ScreensaverSwitcher, SharedFiles
  res/xml/                      home_catcher_config.xml, network_security_config.xml, clock_dream.xml
tools/                          setup-shield.ps1, restore-shield.ps1, setup-firetv.ps1, restore-firetv.ps1
build.ps1
```

Every class is listed in [dart-modules.md](dart-modules.md) and [kotlin-platform.md](kotlin-platform.md).

## State (Riverpod 3)

| Provider | Holds | Rebuilt when |
|---|---|---|
| `appsProvider` (AsyncNotifier) | Installed visible apps, merged with saved order → `LayoutState` | Start, package event, layout change |
| `layoutProvider` | Dock, order, hidden lists | User moves / pins / hides / unhides |
| `settingsProvider` | `AppSettings` | Any settings change |
| `weatherProvider` | Latest `WeatherReading` (fresh or cached) | 30-min timer while home visible; city/units change |
| `focusedAppProvider` | Package of the highlighted tile | Highlight moves |
| `clockProvider` (StreamProvider) | Current minute | Each minute boundary |
| `deviceProvider` | Shield / Fire TV / other | Once at start |

## Main flows

- **Start:** `main.dart` → load `settings.json` and `layout.json` (defaults if missing or broken) →
  `listApps` over the channel → `OrderMerger` → draw. Banners and icons load per tile afterwards.
- **Install / uninstall / update:** `PackageChangeReceiver` → EventChannel → `AppsRepository`
  re-lists, drops that package's cached images → `OrderMerger` → provider update. Focus kept by
  package name, not by index.
- **Home pressed while HomeDeck is on screen (Shield):** `MainActivity.onNewIntent`, checked by
  `HomePressTracker` (no other app covered HomeDeck since it was last shown) → channel call
  `homePressed` to Dart → close menus/settings, close grid, highlight last dock tile.
- **Fire TV catcher:** Amazon home window appears → `HomeCatcherService` → `CatcherGate` checks
  it is the home screen itself (`isAmazonHome`), then enabled / paused / 1.5 s debounce (time since
  boot) → starts `MainActivity` with `EXTRA_FROM_CATCHER` → `homePressed` to Dart (focus back to
  the dock).
- **Weather:** home screen visible and reading older than 30 min → `WeatherService.fetch` →
  save to `weather_cache.json` → provider. Failure keeps the cached reading.
- **Shield screensaver:** the TV's idle timer starts `ClockDreamService` → it reads `settings.json`,
  `weather_cache.json` and the wallpaper copy straight from HomeDeck's files folder → draws the
  clock natively. With Background = Weather sky (default since 1.2.0) it also starts a second
  Flutter engine (`screensaverMain`) for the sky under the clock, destroyed when the screensaver
  stops; Wallpaper and Black run no Flutter. Details: [screensaver.md](screensaver.md).
- **Lifecycle:** `AppLifecycleListener` stops the weather timer when HomeDeck is hidden
  (another app, screensaver) and restarts it on resume.

## Error handling

- Nothing in normal use may crash the home screen. Every channel call is wrapped; a failure
  returns an empty or `null` result and is logged locally (`debugPrint` in debug builds only).
- Broken JSON files load as defaults ([data-storage.md](data-storage.md)).
- Release builds write no log files and send nothing anywhere.
