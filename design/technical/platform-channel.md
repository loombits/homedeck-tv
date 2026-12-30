# Platform channel contract

[Back to index](../technical.md)

## MethodChannel `homedeck/launcher` (Dart → Kotlin)

| Method | Arguments | Returns |
|---|---|---|
| `listApps` | — | `List<Map>`: `package`, `label`, `activity`, `isSystem`, `hasBanner`, `versionCode` |
| `loadBanner` | `package` | `Uint8List?` PNG, 640 px wide at the banner's own shape (640×360 for 16:9) |
| `loadIcon` | `package` | `Uint8List?` PNG 192×192 |
| `launchApp` | `package` | `bool` |
| `openAppInfo` | `package` | `bool` |
| `openSystemSettings` | — | `bool` (1.3.0; opens the TV's own Android Settings; Dart treats any failure or missing answer as false and shows "Not available on this TV") |
| `requestUninstall` | `package` | `bool` (prompt shown; the actual removal arrives as a package event) |
| `isDefaultHome` | — | `bool` |
| `deviceType` | — | `"shield"` / `"firetv"` / `"other"` |
| `requestImagePermission` | — | `bool` granted (true at once if already granted) |
| `listImages` | — | `List<Map>`: `uri` (MediaStore content URI), `name`, `dateTaken` (epoch ms; date added if not taken); newest first, max 500 |
| `readImage` | `uri`, `maxWidth`, `maxHeight` | `Uint8List?` JPEG quality 90, upright, fitted inside the size. `null` unless the URI is a MediaStore one and both sizes are 1–3840 |
| `openAmazonHome` | — | `bool` (Fire TV only); pauses the catcher for 2 minutes first |
| `catcherStatus` | — | `"notSetUp"` / `"on"` / `"off"` |
| `setCatcherEnabled` | `enabled` | `void` |
| `screensaverStatus` | — | `Map`: `componentEnabled`, `isActive` (system screensaver is ours), `canSwitch` (has WRITE_SECURE_SETTINGS) |
| `setScreensaverEnabled` | `enabled`, `previous` (String?, only when turning off) | `Map`: `mode` = `"switched"` / `"openedSettings"` / `"unsupported"` / `"noSettingsPage"` (the TV's screensaver settings page was needed but cannot be opened, e.g. Google TV without WRITE_SECURE_SETTINGS; nothing left switched on), `previous` (String?, only when turning on and switched) |

## MethodChannel `homedeck/launcher` (Kotlin → Dart)

| Method | When |
|---|---|
| `homePressed` | (1) Home pressed while HomeDeck is already on screen: `onNewIntent` with `CATEGORY_HOME` and `HomePressTracker` says no other app covered HomeDeck (no `onStop`) since it was last resumed. "Resumed" cannot be used: Android pauses the activity just before handing it the HOME intent. Not sent when coming back from another app (HomeDeck was stopped first), so the tile that opened that app stays highlighted. (2) Fire TV: any start by the Home catcher, marked with `MainActivity.EXTRA_FROM_CATCHER`, in `onNewIntent` or a cold start in `onCreate`; the extra is removed once read. Either way Dart puts focus back on the dock |

## EventChannel `homedeck/packages`

- Each event: `{"kind": "added" | "removed" | "replaced", "package": "<name>"}`.
- `AppsNotifier` re-lists apps on any event (lists are small; simpler than patching) and, for
  `removed` / `replaced`, drops that app's cached picture first.

## Error rules

- Any Kotlin exception is caught and returned as `null` / `false` / empty list / a safe default
  (`catcherStatus` → `notSetUp`, `screensaverStatus` → empty map, `setScreensaverEnabled` →
  `unsupported`), never thrown across the channel. Unknown method → `notImplemented`.
- In Dart, `LauncherChannel` turns `PlatformException` and `MissingPluginException` into the same
  empty answers (second safety net).
