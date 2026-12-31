# Shield screensaver

[Back to index](../technical.md) · Functional: [screensaver-and-scope.md](../functional/screensaver-and-scope.md)

- Shield (and any other non-Fire-TV Android TV), **off by default**. On Fire TV the Settings
  section is hidden, the switcher answers `unsupported`, and HomeDeck never touches the
  screensaver setting.
- The clock block is drawn natively in Kotlin. With **Animation** (`screensaverBackground: "sky"`)
  a second, short-lived Flutter engine draws the home screen's sky under it; **Solid background**
  (`"solid"`) is fully native with no Flutter engine (low memory, fast start). **Device default** =
  `screensaverEnabled` false: HomeDeck is not the screensaver. Fire TV: unchanged, the component is
  never enabled there.
- **1.2.1 fix, "no sky in the screensaver":** a Shield screenshot showed a dimmed diagonal gradient
  with no panel or text shadow behind the clock: that is the native **Wallpaper** path (the built-in
  wallpaper's base gradient), so the sky engine was never started. 1.2.0 migrated a 1.1.x file with
  "Use wallpaper background" on to Wallpaper (and saved `"wallpaper"` on the next settings save).
  1.2.1 drops Wallpaper; a saved `"wallpaper"` or a missing background reads as Animation (the
  default look) and `"black"` as Solid background, so a Shield that had Wallpaper saved shows the
  sky with no extra step.

## Classes

| Class | Responsibility |
|---|---|
| `ClockDreamService` | `DreamService`. `onAttachedToWindow`: `isInteractive = false` (any key wakes it: `DreamService` wakes on any key before views see it, so the FlutterView never gets keys), `isFullscreen = true`, data read once with `SharedFiles.load`. SOLID: `setContentView(ClockDreamView)`. SKY: see [Weather sky hosting](#weather-sky-hosting-120) |
| `DreamBackground` | `SKY` / `SOLID` (1.2.1). Pure `of(stored)`, JVM-tested: `"solid"` and 1.2.0's `"black"` → SOLID; `"sky"`, 1.2.0's `"wallpaper"` (Wallpaper is gone, so it becomes Animation), missing or unknown → SKY (same rule as Dart `ScreensaverBackground.fromJson`; the old `screensaverUseWallpaper` is no longer read). Unreadable files → `DreamData()` = SOLID |
| `ClockDreamView` | Custom `View`, sizes in design px scaled by `height / 1080` (clock 120, lines 40). Draws the background, then one right-aligned block: time `h:mm a` and date `EEE, d MMM` (`Locale.ENGLISH`, so AM/PM always shows; date only if `showDate`), weather glyph + temperature if a matching reading exists. Inter loaded from the Flutter assets in the same APK (system font as fallback). Ticks 20 ms after each minute boundary (`postDelayed`), then glides the block to the next `DriftPlanner` spot over 2 s (accelerate-decelerate), dipping to 60% opacity halfway |
| Background rule | SKY: the view draws no background (transparent over the sky), the text and glyph paints get a shadow layer (blur 10 u, y 2 u, 70% black) and a rounded 55% black panel (padding 0.8 × line size; 35% before 1.5.3), with the date, weather and glyph white (grey on Solid) is drawn just behind the block, fading with it during the glide; no full-screen dim. SOLID: black. (The 1.2.0 wallpaper drawing, `BuiltInWallpapers.kt` and the `wallpaper.jpg` decode were removed in 1.2.1) |
| `DriftPlanner`, `Spot` | Pure logic, unit-tested: `next(current, blockWidth, blockHeight, screenWidth, screenHeight, random) → Spot`. Whole block inside a 48 px margin; at least 80 px from the last spot (24 random tries, then the farthest allowed corner); a block too big for an axis is centred on it |
| `ScreensaverSwitcher` | Pure on/off decisions (below) behind three small interfaces — `SecureSettingsStore`, `DreamComponent`, `DreamSettingsOpener` — so it is unit-tested on the JVM with fakes. `isOurs(value)` checks a comma-separated list for `com.loombits.homedeck/` |
| `ScreensaverControl` | Android adapters for the switcher: real `Settings.Secure`, `setComponentEnabledSetting`, `ACTION_DREAM_SETTINGS` (opener returns false on `ActivityNotFoundException`); answers `screensaverStatus`; a `SecurityException` mid-switch falls back to opening the settings page, or answers `noSettingsPage` if that page cannot be opened |
| `SharedFiles`, `DreamData`, `DreamWeather` | Reads `settings.json` and `weather_cache.json` (each under 64 KB) with `org.json` from `context.filesDir`. `DreamData`: background, `showDate`, weather. Weather only if on, same lat/lon (within 0.001) and same units. Any error → solid clock with no weather |
| `WeatherGlyph` | Line weather icons (sun, moon, cloud, rain, snow, storm, fog) drawn from canvas shapes, close to the home screen's outlined icons; no icon files |
| `WeatherKind` | WMO code → kind; matches the Dart `WeatherKind` except partly cloudy (1, 2) and overcast (3) are both CLOUDY (no partly glyph). 1.1.0: code 1 moved from CLEAR to CLOUDY |

## Weather sky hosting (1.2.0)

- **Theme (1.5.2):** the screensaver follows Settings → Theme (`settings.theme` from `settings.json`,
  `HomeTheme.of(theme, now)`, so Auto is Christmas Wonderland in December and January). Christmas is
  `ChristmasView(fullScreen: true)`: the village picture fills the screen as it is (no 1.2x zoom, no
  plain band below 900 px, rain and snow fall to the bottom edge). The original sky keeps its 1.2x
  zoom from the top so its land reaches the bottom edge.

- `startSky()`: `FlutterEngine(this, null, false)` (no automatic plugin registration: the Dart side
  needs no plugins), then `dartExecutor.executeDartEntrypoint(DartEntrypoint(appBundlePath,
  "screensaverMain"), listOf(filesDir.path))`. The files folder is passed as an argument, so the
  engine needs no `path_provider`. `FlutterView(this, FlutterSurfaceView(this))` (SurfaceView mode)
  `attachToFlutterEngine`; then `lifecycleChannel.appIsResumed()` because no Activity drives this
  engine's lifecycle (otherwise `SkyView` would never see "in front").
- Layout: a `FrameLayout` with a black background, the FlutterView (match parent) first, then the
  transparent `ClockDreamView` on top. The SurfaceView sits behind the window and punches through
  it; the clock view is drawn over that hole. The FlutterView stays hidden until Flutter's first
  frame, so black shows meanwhile.
- Dart side: `screensaverMain` → `runScreensaverSky` ([dart-modules.md](dart-modules.md)): reads the
  same two JSON files read-only, the home screen's sky full screen at the full tier, no shade, scene from the
  saved reading and the clock, Motion Full → moving (Reduced or system animations off → still).
  Slow-frame step-down as on Home. No network. Each bake logs one line
  (`HomeDeck sky: baked tier=full <kind>/<time> in N ms, moving at 30 fps|still`), so logcat shows
  whether the screensaver's sky started even when it is still (a still sky never logs frame
  windows). Test: the screensaver sky bakes and moves with no `homedeck/launcher` channel.
- Teardown: `stopSky()` in both `onDreamingStopped` and `onDetachedFromWindow` (idempotent):
  `detachFromFlutterEngine`, `lifecycleChannel.appIsDetached()`, `engine.destroy()`. Nothing keeps
  running after wake.
- Failure: any exception while starting → engine destroyed, warning logged (tag `HomeDeck`), the
  clock shows on plain dark (`DreamData.copy(background = SOLID)`).
- Same process as HomeDeck's main engine. While the screensaver shows, HomeDeck is in the
  background, so Home's sky has already freed its images.

## Turning on and off

Settings → Screensaver is one row (1.2.1, `ScreensaverChoice` animation / solid / deviceDefault,
derived from `screensaverEnabled` + `screensaverBackground`). OK → `next`: Animation ↔ Solid only
saves `screensaverBackground`; to Device default runs the **Off** path below; from Device default to
Animation runs the **On** path and saves the background with `screensaverEnabled` (only on
`switched` / `openedSettings`, so a refused switch leaves Device default and shows its message).

- `ClockDreamService` is declared with `android:enabled="false"`, so it does not appear in the
  system screensaver list until the user turns it on.
- **On** (`setScreensaverEnabled(true)`):
  1. If `WRITE_SECURE_SETTINGS` is granted (by `setup-shield.ps1`): read
     `Settings.Secure "screensaver_components"`, then write our component
     (`com.loombits.homedeck/.ClockDreamService`) **first**.
  2. Then `setComponentEnabledSetting(ClockDreamService, ENABLED, DONT_KILL_APP)`. If that fails,
     the old setting is put back (or cleared if there was none), so the TV never points at a
     hidden screensaver.
  3. Result `switched`, with the old value as `previous` (unless it was blank or already ours).
  4. If not granted, or the settings write is refused: show the component and open
     `Settings.ACTION_DREAM_SETTINGS`. Result `openedSettings`. Dart checks `canSwitch` first and,
     if false, shows the "Choose HomeDeck Clock in the list, then press Back" notice before calling;
     it re-checks status on resume.
  5. If that settings page cannot be opened (no activity handles `ACTION_DREAM_SETTINGS`, as on
     Google TV — found in emulator testing 2026-10-22): the component is disabled again so it is
     not left half on. Result `noSettingsPage`. Dart leaves the switch Off and shows
     "Couldn't open this TV's screensaver list. Run setup-shield.ps1 on the PC, then try again."
- **Off** (`setScreensaverEnabled(false, previous)`):
  1. If granted and the current value is ours: write `previous` back. `previous` is checked first:
     it must be one `package/class` name or a comma list of them; if it is missing or fails the
     check, the key is "deleted" so the Shield falls back to its own default. Apps cannot remove a
     secure setting row, so the app writes `null` instead, which reads back as "not set" (the same
     effect as `settings delete`). To verify on the real Shield.
  2. `setComponentEnabledSetting(ClockDreamService, DISABLED, DONT_KILL_APP)` always runs (removes
     it from the list), even if the write in step 1 failed.
  3. A screensaver the user picked meanwhile (current value not ours) is left alone.
  4. The result reports what really happened: `switched` if ours is no longer active (or was not
     active); if ours is still active and could not be replaced (no permission, or the write was
     refused), the TV's screensaver settings page opens and the result is `openedSettings`; if that
     page cannot be opened, the result is `noSettingsPage` (same message as above). The switch is
     saved as Off in every case.
  5. Dart side: when it already knows ours is active and there is no permission, it first shows a
     "Pick another screensaver" notice ("HomeDeck Clock is still the TV's screensaver. Choose another
     one in the list, then press Back."). Toasts: `switched` → "HomeDeck screensaver is off.";
     `openedSettings` without that notice → "Pick another screensaver in the TV's settings."
- `screensaver_enabled` (the system "screensaver on/off") is never changed.
- `deviceType == firetv` → `setScreensaverEnabled` returns `unsupported` and does nothing.
- Results: `switched`, `openedSettings`, `unsupported`, `noSettingsPage` (enum `Mode` in Kotlin,
  `ScreensaverSwitchMode` in Dart; an unknown value reads as `unsupported`).
- **Status shown in Settings:** from `screensaverStatus` — component enabled and system screensaver
  is ours → "On"; enabled but not ours → "Not selected in the Shield's screensaver settings".

## Settings keys (in `settings.json`)

| Key | Default | Use |
|---|---|---|
| `screensaverEnabled` | false | false = Device default; true = Animation or Solid background |
| `screensaverBackground` | `"sky"` | `"sky"` (Animation) / `"solid"`, read by `SharedFiles` (`DreamBackground`). 1.2.0's `"black"` reads as solid, `"wallpaper"` as `"sky"`. The 1.1.x `screensaverUseWallpaper` is no longer read |
| `previousScreensaverComponent` | null | Value to restore when turning off |

## Restore script

- `restore-shield.ps1` (after turning Google's home back on): if `screensaver_components`
  contains `com.loombits.homedeck`, removes only HomeDeck's entry (`Split-ScreensaverSetting`); other
  screensavers in the list stay. If no other safe entry is left, the key is deleted (Shield
  default comes back). Then revokes `WRITE_SECURE_SETTINGS`. The app's own switch then shows
  "Not selected …" and can be turned off. See [adb-scripts.md](adb-scripts.md).

## To verify on the real Shield

- `path_provider`'s support folder equals `context.filesDir` (assumed; test in
  `SharedFiles` reads the file Dart wrote).
- `pm grant … WRITE_SECURE_SETTINGS` succeeds on Shield (Android 11).
- The Shield's default screensaver returns after deleting the key (script) and after the app
  writes `null` (Settings switch).
- Inter loads from `flutter_assets` inside the DreamService.
- Weather sky (1.2.0): the sky engine starts inside the DreamService window (no Activity), shows
  under the clock with no black flash longer than about a second, animates at 30 fps without stepping
  down, the clock stays readable on a bright day sky, any key wakes at once, and memory returns after
  wake (engine destroyed; `adb shell dumpsys meminfo com.loombits.homedeck` before/after).

## Sources

- DreamService: <https://developer.android.com/reference/android/service/dreams/DreamService>
- Granting development permissions with `pm grant`: <https://developer.android.com/tools/adb#pm>

- **1.2.2 full screen:** `ScreensaverSky` wraps `SkyView` in `ClipRect` + `Transform.scale(SkyGeometry.height / SkyGeometry.nearBottom, alignment: topCenter)` so the land (ending at `nearBottom` = 900) reaches the bottom edge. Same raster area; tested in `screensaver_sky_test.dart`.
