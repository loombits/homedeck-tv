# Stack and alternatives

[Back to index](../technical.md)

## Chosen

| Layer | Choice | Why |
|---|---|---|
| UI | **Flutter**, Dart 3 | Fast UI work; D-pad focus code and 10-foot UI rules carry over |
| State | **Riverpod 3** (`flutter_riverpod`) | Simple, testable providers |
| Platform layer | **Kotlin** in `android/` | Home-screen-only jobs need Android APIs (package manager, banners, accessibility) |
| Target | Android only. `applicationId com.loombits.homedeck`, `minSdk 25`, `targetSdk` = latest stable | minSdk 25 covers Fire OS 7 (Android 9) and Shield (Android 11) with margin |
| HTTP | `http` package | Two small GET calls; nothing heavier needed |
| Files | `path_provider` | App-private folder for JSON files and wallpaper copy |
| Time format | `intl` (`DateFormat('h:mm a')`) | 12-hour AM/PM everywhere |
| Image decode for colour | Flutter's own `dart:ui` decoder (scales to 32×18 while decoding), colours counted inline | No extra package; 576 pixels cost less than starting an isolate; `palette_generator` is no longer maintained |

## Alternatives weighed

| Option | For | Against | Verdict |
|---|---|---|---|
| **Flutter + Kotlin** | Fast UI work with hot reload | APK about 10–15 MB larger; cold start slightly slower than native; focus on TV needs careful code | **Chosen** |
| Native Kotlin + Jetpack Compose for TV | Smallest APK, fastest start; Compose for TV has built-in TV focus and tile components | Slower UI work | Not chosen |
| Plain Java + Android views (like cleanyourtv) | Very small and fast; could borrow structure from cleanyourtv | Old-style UI code, slow to build polished animations; no sharing | Not chosen |

- **Accepted trade-offs:** about 10–15 MB extra APK size and a slightly slower cold start. A home
  screen is mostly kept in memory, so warm starts (the normal case after Home) are what matter;
  target is under 1.5 s ([performance.md](performance.md)).

## Not used

- No database (three small JSON files are enough — [data-storage.md](data-storage.md)).
- No router package: four or five screens, plain `Navigator.push` is enough.
- No analytics, crash-reporting or ad SDKs.

## Sources

- Compose for TV: <https://developer.android.com/training/tv/playback/compose>
- Flutter app size: <https://docs.flutter.dev/perf/app-size>
- cleanyourtv: <https://github.com/Gathin23/cleanyourtv>
