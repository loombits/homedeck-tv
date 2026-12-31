# HomeDeck

A clean home screen for **NVIDIA Shield** and **Fire TV**. Your favourite apps, a clock and the weather over a moving sky.
No ads, no account, no tracking.

![HomeDeck's Christmas theme at night, with Santa crossing the sky](docs/images/christmas-night.jpg)

## Two themes

The sky follows the time of day and, if you set a city, your weather. **Auto** shows Christmas in December and January, and Original for
the rest of the year, or you can pick one.

| | Day | Night |
|---|---|---|
| **Original** | ![Original theme by day](docs/images/original-day.jpg) | ![Original theme at night](docs/images/original-night.jpg) |
| **Christmas** | ![Christmas theme by day](docs/images/christmas-day.jpg) | ![Christmas theme at night](docs/images/christmas-night.jpg) |

*The apps in these pictures are made up.*

## What it does

- **Favourites and all apps:** up to 8 favourites in the front row, with every other app below. Hold OK on an app to move it,
  hide it, add it to favourites, see its info or uninstall it.
- **Clock and weather:** big enough to read from the sofa. Weather is optional.
- **Made for the remote:** every screen works with the arrows, OK, Back and Home.
- **Screensaver:** an optional clock over the same sky, on the Shield.
- **Private:** the only thing it ever contacts is the weather service, and only if you set a city.

| All apps | Settings |
|---|---|
| ![All apps](docs/images/all-apps.jpg) | ![Settings](docs/images/settings.jpg) |

## What you need

- An NVIDIA Shield (tested on Android 11) or a Fire TV (tested on a Fire TV Stick 4K Max with Fire OS 8)
- A Windows PC on the same network, once, for the setup
- [Android platform-tools](https://developer.android.com/tools/releases/platform-tools) (`adb`)

Other Android TV boxes may work, but they aren't tested.

## Install

1. Download `HomeDeck-x.y.z.apk` and **Source code (zip)** from the
   [latest release](https://github.com/loombits/homedeck-tv/releases/latest). The same APK works on the Shield and Fire TV; the
   `tools` folder for step 4 is in the zip. You can also [build it](#build-it) yourself.
2. On the TV, turn on ADB debugging and note the TV's IP address.
   - **Shield:** Settings > Device Preferences > About, press OK on **Build** 7 times. Then Developer options > Network debugging.
   - **Fire TV:** Settings > My Fire TV > About, press OK on the device name 7 times. Then Developer Options > ADB debugging.
3. On the PC, use your TV's address in place of `192.168.1.50`:
   ```powershell
   adb connect 192.168.1.50
   adb install HomeDeck-1.5.7.apk
   ```
4. Make it the home screen, from the `tools` folder:
   ```powershell
   .\setup-shield.ps1 -Ip 192.168.1.50     # NVIDIA Shield
   .\setup-firetv.ps1 -Ip 192.168.1.50     # Fire TV
   ```
5. **Turn ADB debugging off again** on the TV.

**What the scripts change**
- **Shield:** turns off Google's home screen (it isn't deleted) and lets HomeDeck switch the screensaver. If the Home button
  wouldn't reach HomeDeck, the script puts Google's home screen back.
- **Fire TV:** turns on HomeDeck's helper, which opens HomeDeck when Amazon's home screen appears. You may see Amazon's screen
  for a moment. A Fire OS update can switch the helper off; run the script again if so.

**To undo it:** run `restore-shield.ps1` or `restore-firetv.ps1` the same way, then uninstall HomeDeck.

## Build it

You need [Flutter](https://docs.flutter.dev/get-started/install) and the Android SDK.

```powershell
cd app
flutter pub get
flutter test
flutter build apk --release
```

The APK is `app/build/app/outputs/flutter-apk/app-release.apk`, signed with your debug key. For your own release key, use
`tools/build.ps1 -Version 1.5.7`. It makes a key in `tools/keystore` the first time. Keep that folder private and backed up.

It's a Flutter app with a small Kotlin layer. How it works: [functional design](design/functional.md),
[technical design](design/technical.md).

## Weather service

Weather comes from [Open-Meteo](https://open-meteo.com/). Its free service is for non-commercial use. If you sell something based
on HomeDeck, you need your own plan with them.

## Contributing, security and licence

- [CONTRIBUTING.md](CONTRIBUTING.md): reporting bugs and changing the code
- [SECURITY.md](SECURITY.md): reporting a security problem, and what HomeDeck can access
- [CREDITS.md](CREDITS.md): the people and projects behind it
- [GPL 3 licence](LICENSE): use it, change it and share it. If you give anyone your own version, you must also give them its
  source code under GPL 3

Copyright (C) 2026 loombits. HomeDeck is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License, version 3, as published by the Free Software Foundation. It comes with no warranty.

**Name and icon:** the licence covers the code and pictures, but gives no right to use the HomeDeck name or icon as your own
brand (GPL 3, section 7e). If you publish a changed version, give it its own name, icon and package name, and say that it is
based on HomeDeck.

HomeDeck isn't made or endorsed by NVIDIA, Amazon, Google or Apple.
