# Data storage

[Back to index](../technical.md)

- **No database.** Three small JSON files and one picture in the app's private files folder
  (`path_provider` `getApplicationSupportDirectory()`, expected to be `context.filesDir`, so the
  Kotlin screensaver can read the same files).
- Kotlin keeps the Home catcher state separately in `SharedPreferences("catcher")`
  ([kotlin-platform.md](kotlin-platform.md)).

## Files

### `layout.json`

```json
{ "schema": 1, "dockPackages": ["com.netflix.ninja"], "order": ["com.plexapp.android"], "hidden": ["com.amazon.example"] }
```

- `dockPackages`: up to 8, in dock order. `order`: grid order. `hidden`: any order.
- A package appears in at most one list. `OrderMerger` enforces this on load.

### `settings.json`

| Key | Type | Default |
|---|---|---|
| `schema` | int | 1 |
| `firstRunDone` | bool | false |
| `wallpaper` | `{"type":"builtin","id":"gradient-1"}` (ids `gradient-1`…`gradient-4`, `abstract-1`…`abstract-3`) or `{"type":"file","name":"wallpaper.jpg","rev":3}` | builtin `gradient-1` |
| `dim` | int 0–80 (step 10) | 40 |
| `weatherOn` | bool | false until a city is set, then true |
| `weatherCity` | string (display name) | null |
| `weatherLat`, `weatherLon` | double | null |
| `units` | `"c"` / `"f"` | `"c"` |
| `showDate` | bool | true |
| `screensaverEnabled` | bool | false (= Settings → Screensaver "Device default") |
| `screensaverBackground` | `"sky"` / `"solid"` | `"sky"` (Animation). 1.2.1: 1.2.0's `"black"` reads as `"solid"`; `"wallpaper"`, missing or unknown as `"sky"`; the 1.1.x `screensaverUseWallpaper` key is no longer read or written |
| `previousScreensaverComponent` | string | null |
| `motion` | `"full"` / `"reduced"` / null | null = this TV's default (Full on every TV since 1.1.1) |
| `theme` | `"auto"` / `"original"` / `"christmas"` | `"auto"` (1.5.0; missing or unknown reads as `"auto"`; no schema change) |

- The Home catcher on/off state is not in this file: it lives only in Kotlin's `CatcherPrefs`
  and is read through `catcherStatus`. An old `catcherEnabled` key from earlier builds is ignored.
- `wallpaper.rev` goes up by one with every newly picked picture. The file name stays
  `wallpaper.jpg`, so the changed `rev` is what makes the home screen reload it.
- The Kotlin screensaver reads `showDate`, `weatherOn`, `weatherLat`, `weatherLon`, `units` and
  `screensaverBackground` (1.2.1: no longer `wallpaper`, `dim` or `wallpaper.jpg`), so these key
  names are a shared contract. The screensaver's Weather sky engine
  (Dart `loadScreensaverData`) also reads `motion` and `weather_cache.json`.

### `weather_cache.json`

```json
{ "schema": 1, "fetchedAt": "2026-10-20T15:30:00+05:30", "temperature": 24.3, "units": "c", "weatherCode": 2, "isDay": true, "lat": 18.52, "lon": 73.86,
  "sunrise": "2026-10-20T00:59:00.000Z", "sunset": "2026-10-20T12:37:00.000Z" }
```

- 1.1.0 adds `sunrise` / `sunset` (UTC, optional). Schema stays 1: older caches load without them
  (the sky then uses `isDay` until the next fetch) and the Kotlin screensaver ignores them.

- Ignored if `lat`/`lon` do not match the current city, or `units` differ (re-fetched).
- Written only after a successful fetch; a failed fetch leaves the old file in place.

### `wallpaper.jpg`

- Copy of the picture chosen in the storage picker, turned upright from its EXIF rotation and
  downscaled to fit 1920×1080, JPEG quality 90 (done in Kotlin `ImageLibrary`). Dart checks the
  JPEG header, writes `wallpaper.jpg.tmp` and renames it over the old copy. Choosing a built-in
  wallpaper deletes it. If it is missing or damaged, the first built-in is shown instead.

## Writing safely

- Every JSON write goes through `JsonFileStore`: write `<name>.tmp`, flush and close, then rename
  over `<name>`. A power cut leaves either the old or the new file, never half of one.
- Writes to the same file are queued one after another, so two writes never use the `.tmp` file
  at the same time. A failed write does not block the next one.
- Layout saves are debounced by 300 ms (a burst of Move steps writes once); settings saves by
  200 ms (holding Left / Right on the dim slider writes once).
- Both are flushed at once whenever the app leaves the resumed state (`HomeDeckApp`'s lifecycle
  listener), because Android may end the process while HomeDeck is in the background.

## Loading tolerantly

- File missing, unreadable, not valid JSON, or `schema` higher than the app understands → defaults.
  Never crash; no error shown (the user just sees a default layout or default settings).
- Unknown keys are ignored; missing keys take their default.
- Leftover `.tmp` files are deleted at start.
- `schema` lets later versions migrate: each file has its own number, starting at 1.

## Built-in assets

- All 7 built-in wallpapers are drawn in code (4 gradients plus Aurora, Dusk and Nebula, which add
  soft colour patches). No photos ship with the app: no download size and no picture licences.
  About says "Built-in wallpapers are drawn by HomeDeck itself".
- Fonts: Inter (SIL Open Font License 1.1) in `assets/fonts/`, also used by the Kotlin screensaver.
