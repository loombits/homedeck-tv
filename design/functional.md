# HomeDeck — Functional Design (index)

- **Technical design:** [technical.md](technical.md)
- **Look and sizes:** [design-guidelines.md](design-guidelines.md)

## What HomeDeck is

- A clean, Apple TV-style home screen for two TV boxes:
  - **NVIDIA Shield** (Android TV 11)
  - **Fire TV Stick 4K** (Fire OS 7 and 8)
- Used only with the TV remote (arrow keys, OK, Back, Home, Menu). No touch, no mouse.
- Designed for viewing from the sofa ("10-foot" screen): large text, large tiles, one clear
  highlighted item at a time. Laid out for a 1080p screen; 4K TVs show the same layout, sharper.
- Works fully on the TV. No account, no server, no tracking. The only thing it fetches from the
  internet is the weather.

## Parts

| Part | Contents |
|---|---|
| [Home screen](functional/home-screen.md) | Clock, date, weather, TV settings shortcut (1.3.0), top shelf, favourites dock, app grid, focus rules, remote keys |
| [App options and Move mode](functional/app-options-and-move.md) | Long-press / Menu options on a tile, moving tiles, how new and removed apps are handled |
| [Settings](functional/settings.md) | Settings screen, Clock, Motion effects, Hidden apps, About |
| [Wallpaper](functional/wallpaper.md) | Seven built-in wallpapers drawn by the app, picking a picture from TV storage, dim level |
| [Weather](functional/weather.md) | City search with HomeDeck's own keyboard, units, refresh, offline and error behaviour |
| [First run](functional/first-run.md) | Welcome steps on first launch |
| [Home button](functional/home-button.md) | Shield: real home screen. Fire TV: "Home catcher", Amazon home escape, fallback, PC scripts, ADB debugging steps, installing on the Shield |
| [Screensaver and scope](functional/screensaver-and-scope.md) | Fire TV: never touches the screensaver. Shield: optional clock screensaver (off by default). What is not in version 1 |

## Rules that apply to every screen

- All times are shown in 12-hour format with AM/PM, e.g. "3:30 PM".
- Exactly one item is highlighted at a time. The highlighted item grows to about 1.1 times its
  size and gets a white outline, so it is easy to spot from across the room.
- Back always goes one step back. On the home screen itself, Back does nothing (it is the home).
- No screen keeps the TV awake. The TV's screensaver always starts on its normal timer
  (on the Shield this may be HomeDeck's own clock screensaver, if turned on).

## App icon and TV banner

- Icon: a white house on a blue tile, with a 2x2 grid of app tiles as its window ("home of apps").
- TV banner (shown in the Shield / Fire TV app rows): the same mark plus the word "HomeDeck" on dark navy.
