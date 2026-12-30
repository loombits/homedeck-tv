# Manifest and permissions

[Back to index](../technical.md)

## `MainActivity`

- `android:exported="true"` (required for a launcher), `launchMode="singleTask"`,
  `clearTaskOnLaunch="true"`, `excludeFromRecents="true"`, `taskAffinity=""`,
  `screenOrientation="landscape"`, `android:banner="@drawable/banner"` (320×180 dp TV banner),
  plus the app icon.
- Intent filters:
  - `MAIN` + `HOME` + `DEFAULT` — lets HomeDeck be picked as home (Shield).
  - `MAIN` + `LEANBACK_LAUNCHER` — shows HomeDeck in the TV's app list (Fire TV and Shield).

## Other components

| Component | Exported | Protection |
|---|---|---|
| `HomeCatcherService` (accessibility) | yes (system binds it) | `android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE"`; config `@xml/home_catcher_config`; label `@string/catcher_label` ("HomeDeck Home catcher"). Enabled by `setup-firetv.ps1` as `com.loombits.homedeck/com.loombits.homedeck.HomeCatcherService` |
| `ClockDreamService` (screensaver) | yes (system binds it) | `android:permission="android.permission.BIND_DREAM_SERVICE"`, `android:enabled="false"` by default; meta-data `@xml/clock_dream` |
| `PackageChangeReceiver` | not in manifest | Registered in code, so nothing outside can call it |

- No other exported components, no content providers.

## `home_catcher_config.xml`

```xml
<accessibility-service
    android:packageNames="com.amazon.tv.launcher"
    android:accessibilityEventTypes="typeWindowStateChanged"
    android:accessibilityFeedbackType="feedbackGeneric"
    android:canRetrieveWindowContent="false"
    android:notificationTimeout="100"
    android:description="@string/catcher_description" />
```

- No `flagRequestFilterKeyEvents`, no `canRequestFilterKeyEvents`: the service cannot see key presses.
- `@string/catcher_description` (in `res/values/strings.xml`): "Opens HomeDeck when Amazon's home
  screen appears. It only learns that Amazon's home screen has opened: it cannot read the screen,
  see remote button presses or send anything anywhere."
- The service also re-checks the event's package in code, in case a Fire OS build ignores
  `packageNames` ([kotlin-platform.md](kotlin-platform.md)).

## Permissions

| Permission | Why | When asked |
|---|---|---|
| `INTERNET` | Weather only (Open-Meteo) | Install time (normal permission) |
| `READ_MEDIA_IMAGES` (API 33+) | Storage picker | Only when the user opens "Pick from TV storage" (skipped if already granted) |
| `READ_EXTERNAL_STORAGE` `maxSdkVersion="32"` | Storage picker on older Android (Fire OS 7/8, Shield 11) | Same |
| `REQUEST_DELETE_PACKAGES` | Show the system uninstall prompt | Install time |
| `WRITE_SECURE_SETTINGS` | Shield: switch the system screensaver in one step | Never asked in the app; granted only by `setup-shield.ps1` over ADB (`pm grant`). Declared with `tools:ignore="ProtectedPermissions"` |

- **Not used:** `QUERY_ALL_PACKAGES` (replaced by `<queries>` below), `WAKE_LOCK`,
  `RECEIVE_BOOT_COMPLETED`, location, microphone.

## `<queries>` (package visibility, Android 11+)

```xml
<queries>
  <intent><action android:name="android.intent.action.MAIN" />
          <category android:name="android.intent.category.LAUNCHER" /></intent>
  <intent><action android:name="android.intent.action.MAIN" />
          <category android:name="android.intent.category.LEANBACK_LAUNCHER" /></intent>
  <intent><action android:name="android.intent.action.MAIN" />
          <category android:name="android.intent.category.HOME" /></intent>
</queries>
```

- The `HOME` entry is needed for `isDefaultHome` and for finding Amazon's launcher.

## Features

- `<uses-feature android:name="android.software.leanback" android:required="false" />`
- `<uses-feature android:name="android.hardware.touchscreen" android:required="false" />`

## Network security config

- `res/xml/network_security_config.xml`: `cleartextTrafficPermitted="false"` for everything; only
  system certificate authorities trusted. Referenced from `<application android:networkSecurityConfig>`.
- `android:allowBackup="false"` (nothing worth restoring; avoids copying settings off the device).

## Sources

- Package visibility: <https://developer.android.com/training/package-visibility/declaring>
- Accessibility service config: <https://developer.android.com/guide/topics/ui/accessibility/service>
- TV app manifest (banner, leanback): <https://developer.android.com/training/tv/get-started/create>
