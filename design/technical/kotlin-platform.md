# Kotlin platform layer

[Back to index](../technical.md)

Package `com.loombits.homedeck`, in `android/app/src/main/kotlin/com/loombits/homedeck/`. All built (1.0.0).
Channel names and payloads: [platform-channel.md](platform-channel.md). Screensaver classes:
[screensaver.md](screensaver.md).

## Classes

| Class | Responsibility |
|---|---|
| `MainActivity` | `FlutterActivity`. Registers `LauncherChannelHandler` and the `homedeck/packages` EventChannel in `configureFlutterEngine`. Registers `PackageChangeReceiver` in `onCreate` (`RECEIVER_NOT_EXPORTED` on API 33+), unregisters in `onDestroy`. Feeds `onResume` / `onStop` to a `HomePressTracker`; `onNewIntent` with `CATEGORY_HOME` sends `homePressed` only when the tracker says it is a Home press (returning from another app also delivers a HOME intent, and then focus must stay put). A start carrying `EXTRA_FROM_CATCHER` (set by the Fire TV Home catcher) always counts as a Home press, in `onNewIntent` and on a cold start in `onCreate`; the extra is removed once read so a recreate does not count it twice. Forwards permission answers to the handler. Never sets `FLAG_KEEP_SCREEN_ON` |
| `HomePressTracker` | Pure logic, JVM-tested. Tells "Home pressed while HomeDeck is on screen" apart from "came back to HomeDeck from another app"; both arrive as a HOME intent in `onNewIntent`, and Android pauses the activity just before handing over any new intent, so "resumed / in front" is false in both (found in emulator testing 2026-10-22). `onResume()` clears a flag, `onStop()` sets it (only another app covering HomeDeck stops it). `isHomePress(isHomeIntent)` = HOME intent AND not stopped since the last resume |
| `LauncherChannelHandler` | Answers MethodChannel `homedeck/launcher` (list below). `PackageManager`, MediaStore and bitmap work runs on a 2-thread background executor; replies are posted back on the main thread. Every failure is answered with null / false / empty, never thrown |
| `ImageLibrary` | Storage picker back end: lists JPEG / PNG / WebP in Pictures and Download through MediaStore (newest first, max 500); `read(uri, maxW, maxH)` accepts only `content://media/…` URIs and sizes 1–3840, decodes with `inSampleSize` from `ImageSampling.sampleSize`, turns the picture upright from EXIF, scales to fit, returns JPEG quality 90. An out-of-memory error is caught by the handler's background runner (it catches `Throwable`) and answered as null |
| `ImageSampling` | Pure decode-size maths, JVM-tested (in `ImageLibrary.kt`). `sampleSize(w, h, boxW, boxH)`: largest power of two that still leaves the picture at least as big as the box on one side, so both decoded sides stay under twice the box whatever the shape (a 40000×1080 panorama is never decoded at full size). `coverSampleSize`: largest power of two that keeps both sides at least the box size (for centre-crop; was used by the screensaver wallpaper, unused since 1.2.1 and kept with its tests). Bad sizes → 1 |
| `PackageChangeReceiver` | Context-registered `BroadcastReceiver` for `PACKAGE_ADDED`, `PACKAGE_REMOVED`, `PACKAGE_REPLACED` (data scheme `package`). Ignores `REMOVED`/`ADDED` with `EXTRA_REPLACING=true` (an update sends `REPLACED` too). Forwards `{kind, package}` to the EventChannel sink |
| `HomeCatcherService` | `AccessibilityService` (Fire TV). Acts only on `TYPE_WINDOW_STATE_CHANGED`, and only when `CatcherGate.isAmazonHome(package, className)` says the window is Amazon's home screen itself (not its search, detail, notification or app-library windows). Then asks `CatcherGate.shouldLaunch`; if allowed, keeps the launch time (`SystemClock.elapsedRealtime`, time since boot) in memory only, and starts `MainActivity` with `FLAG_ACTIVITY_NEW_TASK or FLAG_ACTIVITY_REORDER_TO_FRONT` plus `MainActivity.EXTRA_FROM_CATCHER`. `ActivityNotFoundException` / `SecurityException` are ignored (Amazon's home just stays). `onInterrupt` does nothing. Reads no window content, filters no keys, logs nothing |
| `CatcherGate` | Pure logic, JVM-tested. Holds `AMAZON_LAUNCHER` (`com.amazon.tv.launcher`), `AMAZON_PAUSE_MS` = 120,000 and `DEBOUNCE_MS` = 1,500. `isAmazonHome(package, className)`: package must be Amazon's launcher; no class name → yes (package alone decides); else yes if the class is `com.amazon.tv.launcher.ui.HomeActivity` / `HomeActivity_vNext` or contains "Home" (any case). These class names are not yet confirmed on a real Stick. `shouldLaunch(wallNow, enabled, pausedUntil, elapsedNow, lastLaunchElapsed)` = enabled AND not paused AND (no launch yet OR elapsedNow − lastLaunchElapsed ≥ 1,500 ms). `isPaused`: `pausedUntil` is ahead of the wall clock by no more than 2 minutes; a value further ahead can only come from a clock that went back (for example after a reboot) and is ignored. `isServiceListed(services, package, class)`: true only for our exact component in the colon-separated list, in full (`pkg/pkg.Cls`) or short (`pkg/.Cls`) form |
| `CatcherPrefs` | `SharedPreferences("catcher")`: `enabled` (default true), `pausedUntil` (wall-clock epoch ms, so the pause survives a restart). The last launch time is not stored (it lives in the service's memory). `status()` → `notSetUp` unless `isServiceListed` finds us in `ENABLED_ACCESSIBILITY_SERVICES`, else `on` / `off`. `AMAZON_PAUSE_MS` points to `CatcherGate`. The only store of the on/off state (not kept in `settings.json`); Dart reads it with `catcherStatus` and changes it through `setCatcherEnabled` |
| Screensaver classes | `ClockDreamService`, `ClockDreamView`, `DreamBackground`, `DriftPlanner`, `ScreensaverSwitcher`, `ScreensaverControl`, `SharedFiles` / `DreamData` / `DreamWeather`, `WeatherGlyph`, `WeatherKind`: see [screensaver.md](screensaver.md) |

### Resources

- `res/values/strings.xml`: `catcher_label` "HomeDeck Home catcher" and `catcher_description`
  (shown in the TV's accessibility settings; says it only learns that Amazon's home opened and
  cannot read the screen, see button presses or send anything).
- `res/xml/home_catcher_config.xml`, `res/xml/clock_dream.xml`, `res/xml/network_security_config.xml`:
  see [manifest-permissions.md](manifest-permissions.md).

## `LauncherChannelHandler` methods

| Method | What it does |
|---|---|
| `listApps` | `queryIntentActivities` for `MAIN`+`LAUNCHER` and `MAIN`+`LEANBACK_LAUNCHER`; de-duplicate by package (prefer the leanback activity); drop HomeDeck itself; return package, label, activity, `isSystem` (`FLAG_SYSTEM` and not `FLAG_UPDATED_SYSTEM_APP`), `hasBanner`, `versionCode` |
| `loadBanner(package)` | Activity banner → application banner → `null`. Drawn 640 px wide at the banner's own shape (640×360 for 16:9; 640×360 if the size is unknown), PNG bytes |
| `loadIcon(package)` | Activity icon → application icon, rendered at 192×192 px, PNG bytes |
| `launchApp(package)` | Leanback launch intent first (`getLeanbackLaunchIntentForPackage`), then normal launch intent; `FLAG_ACTIVITY_NEW_TASK`. Returns false if neither exists or start fails |
| `openAppInfo(package)` | `Settings.ACTION_APPLICATION_DETAILS_SETTINGS`; returns false if no activity handles it |
| `openSystemSettings` | `start(Intent(Settings.ACTION_SETTINGS))`: the TV's own Android Settings; returns false if no activity handles it (`ActivityNotFoundException`). No new permission, no manifest change |
| `requestUninstall(package)` | `Intent.ACTION_DELETE` with `package:` URI (system prompt). Needs `REQUEST_DELETE_PACKAGES` |
| `isDefaultHome` | `resolveActivity(MAIN+HOME, MATCH_DEFAULT_ONLY)` package == ours |
| `deviceType` | `hasSystemFeature("amazon.hardware.fire_tv")` → `firetv`; `Build.MANUFACTURER` NVIDIA → `shield`; else `other` |
| `requestImagePermission` | Already granted → true at once. Else runtime request for `READ_MEDIA_IMAGES` (API 33+) or `READ_EXTERNAL_STORAGE` (≤32); the answer arrives through `MainActivity.onRequestPermissionsResult` |
| `listImages` | `ImageLibrary.list()`: `MediaStore.Images` JPEG/PNG/WebP where `RELATIVE_PATH` is under `Pictures/` or `Download/` (API 29+), or `DATA` path check on older versions; returns content URI, name, date taken (date added if none); newest first, max 500 |
| `readImage(uri, maxW, maxH)` | `ImageLibrary.read()`: MediaStore URIs only, max size 1–3840 px (else null), EXIF upright, JPEG bytes (480×270 thumbnails; 1920×1080 wallpaper copy) |
| `openAmazonHome` | Sets `CatcherPrefs.pausedUntil = now + 120,000 ms` (2 minutes), then starts `MAIN`+`HOME` with package `com.amazon.tv.launcher` |
| `catcherStatus` | `CatcherPrefs.status()`: `notSetUp` if our exact component is not in `Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES`; else `on` / `off` from `CatcherPrefs.enabled` |
| `setCatcherEnabled(bool)` | Writes `CatcherPrefs.enabled` |
| `setScreensaverEnabled`, `screensaverStatus` | See [screensaver.md](screensaver.md) |

## Notes

- **Background start from the catcher:** Android 10+ limits starting activities from the
  background, but an accessibility service bound by the system is exempt
  ([Android docs](https://developer.android.com/guide/components/activities/background-starts)).
  Fire OS 7 is Android 9, so no limit there. To be confirmed on a real Fire OS 8 device.
- **Why not `LauncherApps.Callback`:** a plain receiver is enough while HomeDeck's activity is alive;
  after a process restart, `listApps` runs at start anyway.
- **Kotlin unit tests** (JVM, no device, 44 tests, including `ImageSamplingTest` and `HomePressTrackerTest`):
  see [build-tests.md](build-tests.md).
