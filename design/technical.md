# HomeDeck — Technical Design (index)

- **Functional design:** [functional.md](functional.md)
- **Look and sizes:** [design-guidelines.md](design-guidelines.md)

One Flutter project, Android only. Flutter draws every screen; a thin Kotlin layer does the jobs
only a home-screen app can do (list apps, read banners, start apps, react to installs, the Fire TV
Home catcher). No server, no database, no accounts. The only network calls are outgoing HTTPS to
Open-Meteo for weather.

## Parts

| Part | Contents |
|---|---|
| [Stack and alternatives](technical/stack.md) | Flutter + Kotlin chosen; native Compose for TV and plain Java weighed; packages |
| [Architecture](technical/architecture.md) | Layers, folder layout, state, data flow, error handling, diagram |
| [Dart modules and classes](technical/dart-modules.md) | Every Dart class under `lib/` and its job |
| [Kotlin platform layer](technical/kotlin-platform.md) | `MainActivity`, channel handler, `ImageLibrary`, package events, `HomeCatcherService`, `CatcherGate`, `CatcherPrefs` |
| [Shield screensaver](technical/screensaver.md) | `ClockDreamService`, `ClockDreamView`, `DriftPlanner`, `ScreensaverSwitcher` / `ScreensaverControl`, `SharedFiles`, files it reads |
| [Platform channel contract](technical/platform-channel.md) | Every method and event on `homedeck/launcher` and `homedeck/packages` |
| [Manifest and permissions](technical/manifest-permissions.md) | Intent filters, `<queries>`, permissions, accessibility config, network security config |
| [Data storage](technical/data-storage.md) | `layout.json`, `settings.json`, `weather_cache.json`, wallpaper copy, schema versions, atomic writes |
| [Security](technical/security.md) | Network, accessibility scope, ADB scripts, signing key |
| [Performance](technical/performance.md) | Caching, lazy loading, isolates, start-up target |
| [PC scripts](technical/adb-scripts.md) | `HomeDeckAdb.psm1`, `setup-shield.ps1`, `restore-shield.ps1`, `setup-firetv.ps1`, `restore-firetv.ps1`, `check-adb-closed.ps1` |
| [Build, versioning and tests](technical/build-tests.md) | `build.ps1`, release key, version scheme, output files, tests (196 Dart, 47 Kotlin, 73 Pester), emulator check |

## Diagrams

- Architecture overview: [diagrams/architecture.png](diagrams/architecture.png)

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Amazon breaks the Home catcher in a Fire OS update | Home goes to Amazon's home again | Re-run `setup-firetv.ps1`; documented remap fallback; Settings shows catcher status |
| Flutter focus handling on TV | Lost or jumping highlight with the remote | One `GridNavigation` helper owns all arrow-key moves; widget tests for every move ([build-tests.md](technical/build-tests.md)) |
| Shield stock launcher disabled | Google's recommendations rows gone | `restore-shield.ps1` turns it back on in one step |
| Fire OS accessibility setting reset after reboot | Catcher off until set up again | Status line in Settings; re-run the script |
| Background-start rules on Android 10+ | Catcher's start of HomeDeck could be blocked | Accessibility services bound by the system are allowed to start activities ([Android docs](https://developer.android.com/guide/components/activities/background-starts)); to be confirmed on a real Fire TV |

## Unverified items (prove on real devices)

| Item | How to check |
|---|---|
| Home catcher on Fire OS 7 and 8 (Fire TV Stick 4K) | Install, run the script, press Home 20 times, after wake and after restart |
| Which Fire TV apps provide a wide banner | Look at the grid on the real stick |
| `ACTION_APPLICATION_DETAILS_SETTINGS` exists on Fire TV | Try App info on the stick |
| `isDefaultHome` answer on Shield after the script | Settings → Home button status |
| Shield screensaver: `pm grant WRITE_SECURE_SETTINGS`, files-folder path shared with Kotlin, default screensaver returns after restore and after the app writes an empty value | See [screensaver.md](technical/screensaver.md#to-verify-on-the-real-shield) |
| Shield setup: Home chooser or HomeDeck after `setup-shield.ps1`; release APK installs and updates | Run the [Install on the Shield](functional/home-button.md#install-on-the-shield) steps |
| Amazon home package name `com.amazon.tv.launcher` on Fire OS 8 | `adb shell cmd package resolve-activity -c android.intent.category.HOME` |
| Amazon home-screen class names used by the catcher (`com.amazon.tv.launcher.ui.HomeActivity`, `HomeActivity_vNext`, or any class containing "Home"); they are guesses. If wrong, Home presses are missed (or search / detail windows pull HomeDeck in front) | On the Stick, with Amazon's home showing: `adb shell dumpsys activity activities`, read the resumed activity; also open voice search and an app's detail page and check their class names do not contain "Home". Update `CatcherGate.AMAZON_HOME_CLASSES` |
