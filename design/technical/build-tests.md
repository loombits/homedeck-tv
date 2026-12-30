# Build, versioning and tests

[Back to index](../technical.md)

## Versioning

- Scheme `major.minor.patch` plus a build number that goes up on every build
  (pubspec `version: 1.0.0+1`). Features → minor, fixes → patch. A delivered version is never re-used.
- Shown in About as "1.0.0 (build 1)" via `package_info_plus`.

## `build.ps1 -Version x.y.z`

1. Validate the version string (`major.minor.patch`). **Refuse** if `output\HomeDeck-x.y.z.apk`
   already exists: a delivered version is never re-used.
2. Find `flutter`, `keytool` and `apksigner` (Android SDK build-tools).
3. Prepare the release key in `tools\keystore` (created once if neither file exists; see
   [security.md](security.md#release-signing)) and set the four `HOMEDECK_*` signing variables.
4. Read the build number from `pubspec.yaml`, add 1, write `version: x.y.z+N`.
5. Run `flutter test`, then the Kotlin unit tests (`gradlew :app:testDebugUnitTest`); stop on any failure.
6. `flutter build apk --release`.
7. `apksigner verify --print-certs`: the APK's certificate SHA-256 must match the release key's,
   else stop and copy nothing.
8. Copy the APK to `HomeDeck\output\HomeDeck-x.y.z.apk`, and the top-level `tools\*.ps1` /
   `*.psm1` to `HomeDeck\output\tools\` — not `build.ps1`, not `tools\keystore`, not `tools\tests`.
9. Print the file name, size, SHA-256 and version; remove the signing variables.

- One universal APK (both devices are 32-bit/64-bit ARM; a single file keeps sideloading simple).
- Exit code 0 on success, 1 on any failure.

## Tests

Current totals (1.3.0 TV settings shortcut, 2026-11-12): **196 Dart tests**, **47 Kotlin
JVM tests** (CatcherGate 11, DreamBackground 3, DriftPlanner 5, HomePressTracker 3, ImageSampling 7,
ScreensaverSwitcher 17, WeatherKind 1; not changed in 1.3.0), **73 Pester tests** (no script change since 1.2.0).

### Dart unit tests

Files in `app/test/`: `domain/` (order merger, banner shape, layout state, time text, app
settings, sky scene), `data/` (layout store, apps repository, settings store, weather service), `features/` (grid navigation, sky), `widgets/` (home screen, move mode, app options,
settings screen, first run, effects, weather sky), with shared fakes in `helpers/fakes.dart`.

| Subject | Cases |
|---|---|
| `OrderMerger` | keeps saved order; appends new apps at the end (alphabetical among new); drops uninstalled from dock, order and hidden; never lists HomeDeck; package in two lists → kept in the first only |
| `BannerShape` | 16:9 wide; 1.5 exactly wide; 1:1 not wide; zero height safe |
| `LayoutStore` / `JsonFileStore` | missing file → defaults; corrupt JSON → defaults; higher schema → defaults; leftover `.tmp` removed; write is temp + rename |
| `WeatherService` | parses geocoding results (0, 1, 5 matches); parses current weather; sunrise/sunset local times turned into UTC with `utc_offset_seconds`, kept in the cache, broken ones left out; asks for `daily=sunrise,sunset`; bad JSON / timeout → failure keeps cache; cache ignored when city or units change |
| `SkyScene` | every WMO group → kind (0 clear, 1-2 partly, 3 overcast, unknown → overcast); drizzle 0.5 / heavy 1.3; no reading or a 4 h old one → clear; sunrise/sunset ±45 min edges; an older day's sun times; `isDay` only from a fresh reading, else the local hour; bird slots per scene; moon phase against known full and new moons; sun times over 7 days old ignored; moon phase only at night (day scenes equal from day to day); southern flag from latitude |
| Sky (`features/sky_test.dart`) | every kind × time × tier bakes and paints; light tier keeps only the nearest cloud layer and halves rain; light tier bakes a back sky (same size as the sky) and a front land covering only the bank-to-hills rows, frees the strip images and paints without them; a light job cancelled after the backdrop pieces frees each image once; drizzle / heavy drop counts; birds from both sides, inside 255-610 px, all 3 wing frames, pure function of time; lightning under 0.6 s per 11 s; moon shadow sides and southern mirror; landscape shape unchanged by weather/time; a bake job runs in pieces and a cancelled one frees its images |
| `TimeText` | "3:30 PM", "12:05 AM", "12:00 PM"; date format; stale line today vs earlier day |
| `GridNavigation` | every arrow from dock, grid edges, clock corner (Left from the clock now goes to `TvSettingsPos`); remembered column; empty dock / empty grid |
| `LayoutState` | pin limit 8; unpin; hide/unhide; move rules (not past gear, not into full dock) |
| `AppSettings`, `MotionEffects` | defaults; round trip; tolerant read (newer schema, wrong types, old `catcherEnabled`); dim clamping; screensaver background read (1.2.0 black/wallpaper → solid, missing/unknown and the old switch → sky; old key not written); `ScreensaverChoice.of` (off → Device default, on → Animation / Solid) and the OK cycle; weather only with a whole city; clearing previous screensaver and motion; TV default (Full on every TV since 1.1.1, Reduced while unknown); Full / Reduced flags |
| `SettingsStore` | missing / corrupt / newer file → defaults; overlapping writes in order; a failed write does not block the next; debounced atomic save; `flush`; leftover `.tmp` removed; wallpaper copy accepts only JPEG and can be deleted |

### Widget tests

- D-pad: dock ↔ grid ↔ clock corner, grid scrolling, Back closes grid, Home resets focus.
- TV settings shortcut (`tv_settings_shortcut_test.dart`, 7 tests, 1.3.0): button shown; Up then
  Left highlights it; OK calls `openSystemSettings` once and does not open HomeDeck's Settings; a
  false answer shows "Not available on this TV"; Right returns to the clock; Down and Back return
  to the dock tile. `FakeLauncherChannel` counts `openSystemSettings` calls and returns a set answer.
- Move mode: pick up, move in dock and grid, drop with OK and with Back, order saved.
- Options menu: long-press OK and Menu open it; "Add to favourites" greyed when dock full; Uninstall
  hidden for system apps.
- Focus kept on the same package after a simulated package event.
- Settings: Screensaver section absent when device is Fire TV; Amazon home absent on Shield;
  a `noSettingsPage` answer keeps the switch Off and shows the "Couldn't open this TV's
  screensaver list" message, and the channel reads `noSettingsPage` correctly. Screensaver row
  (1.2.1): Device default by default; OK → Animation turns it on (remembers the previous one), OK →
  Solid background changes only the look (no channel call), OK → Device default puts the previous
  one back; an old 1.2.0 Wallpaper file shows Solid background, "In use as the TV's screensaver";
  turning off from Solid without the permission asks to pick another. Fire TV: stepping through
  every section pane never shows Animation, Solid background or Device default, and no screensaver
  channel call is made.
- Screensaver sky (`screensaver_sky_test.dart`): full-screen `SkyView` at the full tier without
  `SkyShadePainter`, rain scene from the reading, bakes and animates; bakes and moves at the full
  tier with no `homedeck/launcher` channel (mock records no call); Reduced and system
  "animations off" give a still frame; Home's `SkyView` keeps its shade; `loadScreensaverData`
  keeps only a matching reading (other city, other units, weather off → none), broken or missing
  files → defaults, and a `settings.json.tmp` is left alone.
- First run: five pages once; Skip to home; Back on page 1 ends for good; Back on later pages;
  picking a city turns weather on and moves on.
- Effects: glide frame follows focus into the grid and back, snaps (no sheen) while an arrow is
  held, hidden on the clock corner; entrance on return; clock cross-fade; Reduced has none of
  them; choosing Full on a Fire TV turns them on.
- Effects (1.1.0): the weather sky moves in Full motion and is still in Reduced.
- Weather sky: Reduced (Fire TV) = still frame, nothing scheduled, light tier; Full (Shield) = plain
  sky during the entrance, then time advances 1 s per second; stops under Settings, with the grid open
  and in the background (images freed), rebaked and moving again on return; TV type unknown = nothing
  baked; a new scene waits 1 s, bakes in pieces while the old one stays, then cross-fades from a
  snapshot that is gone after 2 s; Reduced swaps at once; slow frames step full → light → still.
  1.2.1: slow frames in the warm-up or during a bake are not counted; a still step down is cleared
  on return to the front and a light one when uncovered (full tier rebaked); frames are asked for
  29-31 times in one second (not 60).
  Light tier: baked backdrop, the time moves 15 times a second (full 30); 14 ms frames step full down;
  23 ms ones keep the light tier moving, 41 ms ones step it to still; `HomeDeck sky:` lines: `baked`
  after a bake, then frame windows after a bake, every 10th window and on a step down. Helper
  `warmUp` feeds the skipped warm-up frames.
  Helper `bakeSky` / `HomeHarness.settleSky` waits the bake delay and pumps the pieces.
- Top shelf: the highlighted app's name follows focus, "Settings" for the gear with no icon, no big
  icon anywhere; a wide banner shows at 256×144, 18 px above the name; square art is left out.
- Lifecycle: pending layout and settings are written when HomeDeck leaves the front.
- Weather corner: shows the fetched reading; offline keeps the earlier reading with "updated";
  weather off leaves the spot empty.

### Kotlin unit tests (JVM, `gradlew :app:testDebugUnitTest`)

| Subject | Cases |
|---|---|
| `CatcherGate` (11) | disabled → no; paused → no; pause ends exactly at `pausedUntil`; a pause more than 2 minutes ahead is ignored; within 1.5 s of last launch → no; debounce ends at exactly 1.5 s; debounce uses time since boot, not the wall clock; otherwise yes; only Amazon's home screen counts (`isAmazonHome`); without a class name the package decides; `isServiceListed` matches only our exact component |
| `HomePressTracker` (3) | Home while on screen counts even though the activity was paused; coming back from another app (stopped first) does not; an intent without the HOME category never counts |
| `DreamBackground` (3) | stored `sky` → SKY, `solid` → SOLID; 1.2.0 `black`/`wallpaper` → SOLID; missing/unknown → SKY |
| `ScreensaverSwitcher` (17) | on with grant: saves previous, writes ours, does not save ours as previous; on writes the setting before showing the component and rolls back if that fails; on without grant or with a refused write: opens settings, writes nothing; on / off without grant on a TV with no settings page: `noSettingsPage`, component left hidden; off: restores previous; off with empty previous: deletes key; off with an invalid previous: clears the key instead of writing it; off when current is not ours: leaves it; off without grant while ours is active: opens settings instead of claiming it is back; off without grant when ours is not active: just hides the component; off hides the component even when the write is refused; valid component lists; recognises ours in a list; Fire TV: unsupported, no changes |
| `ImageSampling` (7) | panorama and tall pictures shrunk until the long side fits; small picture not sampled; exact and double sizes; big photo keeps at least box size on one side; nonsense sizes → 1; `coverSampleSize` keeps both sides at least the screen |
| `DriftPlanner` (5) | result always inside screen minus 48 px margin for many random seeds and screen sizes; moves at least 80 px; block larger than screen handled (centred) |
| `WeatherKind` (1) | WMO code mapping matches the Dart one (1, 2, 3 → CLOUDY since 1.1.0) |

### Devices

- **Android TV emulator** (1080p, API 30): all screens, remote-only walk, screenshots.
- **Emulator check (2026-10-22):** Android TV AVD, 1920x1080. Remote-only walk of first
  run, home, effects, menus, move mode, every Settings section, screensaver and HOME handling:
  all passed. 0% janky frames on the emulator.
  Three fixes came out of it: the `noSettingsPage` screensaver result
  ([screensaver.md](screensaver.md)), `HomePressTracker` ([kotlin-platform.md](kotlin-platform.md)),
  and the Dim level bar (segments 12 px tall, filled ones in the accent colour; they were invisible).
  - Google TV note: `cmd package set-home-activity` alone does not make HomeDeck the home; the
    Google TV launchers (`launcherx` and `tvlauncher`) must also be disabled, as `setup-shield.ps1`
    does ([adb-scripts.md](adb-scripts.md)).
- **Real Shield:** setup script, default-home status, screensaver on/off and restore.
- **Real Fire TV Stick 4K:** Home catcher (Home presses, after wake, after restart), Amazon home
  escape, banners, App info, storage picker. The catcher cannot be tested on an emulator.

### Scripts

- 73 Pester tests in `tools/tests/HomeDeckAdb.Tests.ps1`, written in Pester 3.4 syntax (the
  version built into Windows PowerShell 5.1): IP validation, device kind, stock launcher choice,
  component lists (split, safe check, add / remove / find), Home resolve parsing, `pm list
  packages` parsing, `Split-ScreensaverSetting` (restore keeps other screensavers, unsafe entries
  flagged), `Invoke-RestoreStep` (a failed or throwing step does not stop the next) ([adb-scripts.md](adb-scripts.md)). Not run by `build.ps1`.

## Icon and banner assets

- Sources: `resources/icon/homedeck-icon.svg` (launcher icon) and `resources/icon/homedeck-banner.svg`
  (320x180 `android:banner`). Hand-drawn shapes, no third-party glyphs, so no icon licence applies.
- `tools/make_icons.py` renders them with `resvg_py` (+ Pillow) into the mipmap densities, the adaptive
  icon (white house foreground in the 66% safe zone, #4C8DFF background) and `drawable-xhdpi/banner.png`.
  Rerun it after editing either SVG.

## GitHub release

Pushing a tag such as `v1.5.6` runs `.github/workflows/release.yml`, which makes a draft release. Add the signed
`output/HomeDeck-x.y.z.apk` to the draft, then publish it. The signing key stays on the PC and is never given to GitHub.
