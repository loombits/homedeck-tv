# Security

[Back to index](../technical.md)

## Network

- Only outbound HTTPS, to two hosts:
  - `geocoding-api.open-meteo.com` — city search (city name sent).
  - `api.open-meteo.com` — current weather (latitude, longitude, units sent).
- Cleartext HTTP is blocked by the network security config ([manifest-permissions.md](manifest-permissions.md)).
- `WeatherService.httpsGet` (`dart:io` `HttpClient`) refuses any non-HTTPS URL, follows no
  redirects, applies the 10-second limit itself (connection and whole request), force-closes the
  client on every exit (so a timed-out request leaves no open socket), accepts status 200 only and
  stops reading past 256 KB. Answers are parsed defensively (bad JSON
  or missing fields → treated as a failed fetch; the cached reading stays).
- Fetches happen only while the home screen is visible (on show, then every 30 minutes); never in
  the background or while another app is open.
- No listening ports, no local server, no analytics, no crash reporting, no ads, no accounts.
- No secrets in the app: Open-Meteo needs no key.

## Accessibility service (Fire TV Home catcher)

- Receives only window-change events, and only from `com.amazon.tv.launcher`; the package is
  checked again in code, and only Amazon's home screen itself counts (class name contains "Home",
  or no class name given), not its search, detail or notification windows.
- `canRetrieveWindowContent="false"`: cannot read anything on screen.
- No key-event filtering: cannot see remote presses.
- Its only action is to bring HomeDeck's own `MainActivity` to the front, at most once per 1.5 s
  (timed with time since boot, which never jumps), and not during the 2-minute Amazon-home pause.
  A pause set more than 2 minutes ahead (clock behind after a reboot) is ignored, so it cannot
  silence the catcher.
- Stores only `enabled` and `pausedUntil` in private preferences; the last launch time is kept in
  memory only. Nothing logged, nothing sent.
- Can only be turned on by the user from a PC over ADB (or the TV's accessibility menu).
  "Set up" is detected only for HomeDeck's exact component in the enabled list.

## Screensaver (Shield)

- `ClockDreamService` is protected by `BIND_DREAM_SERVICE`; only the system can start it.
- `WRITE_SECURE_SETTINGS` is used for one key only, `screensaver_components`, and only from the
  Settings switch; `screensaver_enabled` is never touched. `restore-shield.ps1` revokes it.
- The screensaver only reads HomeDeck's own private files (JSON capped at 64 KB each).

## Other components

- `PackageChangeReceiver` is registered in code, not exported.
- No content providers. `allowBackup="false"`.
- Uninstall goes through the system's own confirmation prompt; HomeDeck cannot remove apps silently.

## Files

- All data in app-private storage, unreadable by other apps.
- Pictures from shared storage are read only after the user picks "Pick from TV storage" and grants
  permission; the chosen picture is copied, and nothing else is kept.
- Kotlin `readImage` accepts only MediaStore image URIs and sizes 1–3840 px, so Dart cannot make
  it read any other file or allocate a huge bitmap. The wallpaper copy is re-encoded as JPEG and
  its header checked before it is saved.

## PC scripts

- Validate the IP address (IPv4, each part 0–255 without leading zeros, optional `:port`
  1–65535) before calling adb.
- Check the device kind first (model `AFT*` / maker Amazon = Fire TV, `SHIELD*` / NVIDIA = Shield;
  anything else stops) so a script never changes the wrong TV.
- Pass arguments to adb as separate values (no string-built shell commands from user input).
  Values written with `settings put` are single-quoted for the TV's shell and refused if they
  contain a quote; only validated component lists or digits are ever written.
- Package names given with `-StockLauncher` are validated and can never be HomeDeck itself.
- Store nothing: no IPs, no logs, no keys.
- Every script ends with "Turn ADB debugging off again on the TV", the menu path, and the
  `check-adb-closed.ps1` command.
- Details: [adb-scripts.md](adb-scripts.md).

## Release signing

- `app/android/app/build.gradle.kts` creates the `release` signing config **only** when the
  environment variable `HOMEDECK_KEYSTORE_FILE` is set (with `HOMEDECK_KEYSTORE_PASSWORD`,
  `HOMEDECK_KEY_ALIAS`, `HOMEDECK_KEY_PASSWORD`). Without them (plain `flutter build apk
  --release`) the debug key is used. Nothing secret is stored in the Gradle file.
- `tools/build.ps1` sets those variables for its own run and removes them at the end.
- The key lives in `tools/keystore/` (`homedeck-release.jks`, PKCS12, RSA 4096, plus
  `key.properties` with a random 32-character password). Created once by `build.ps1`; the
  password is never printed. A `.gitignore` of `*` sits in the folder, and `build.ps1` never
  copies it to `output/`.
- `build.ps1` refuses to create a new key if only one of the two files is there (a new key would
  stop existing installs from updating).
- Keep a private copy of `tools/keystore/`: losing the key means new builds cannot install over existing ones.
- Only APKs that `apksigner` confirms carry the release certificate are copied to `output/`;
  debug-signed builds never are.

## Residual risks

- Leaving ADB debugging on lets any approved device on the home network control the TV — the
  scripts remind the user to turn it off.
- Picked wallpaper files are decoded by Android's image decoder; size is capped by downscaling
  while decoding (`ImageSampling`, safe for very long panoramas too), and an out-of-memory error
  is caught and answered as "no picture". The screensaver decodes its wallpaper the same way.
