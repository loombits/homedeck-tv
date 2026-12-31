# Settings

[Back to index](../functional.md)

## How to get there

- The **gear tile** at the end of the dock row, then OK.
- Or press Up from the dock to highlight the clock corner, then OK or Menu.

## Layout

- Full screen over a darker version of the wallpaper (the usual dim plus an extra 30% black).
  Colours and sizes follow [design-guidelines.md](../design-guidelines.md).
- Left: a list of sections. Right: the highlighted section's options.
- **List:** Up / Down move; Right or OK enters the section; Back returns to the home screen with
  the highlight where it was.
- **Inside a section:** Up / Down move between rows (greyed-out rows are skipped); OK acts or flips
  a switch; Left / Right work sliders and picture strips, otherwise Left goes back to the list;
  Back goes back to the list.
- Switch rows show "On" / "Off" on the right. A greyed-out row shows why underneath (e.g.
  "Choose a city first").

| # | Section | Contents | Details |
|---|---|---|---|
| 1 | Wallpaper | Built-in set, Pick from TV storage, Dim level (behind Settings and first run; Home uses the weather sky since 1.1.0) | [wallpaper.md](wallpaper.md) |
| 2 | Theme (1.5.0) | One row, OK steps through Auto / Original / Christmas | [below](#theme) |
| 3 | Weather | Show weather, City, Units | [weather.md](weather.md) |
| 4 | Clock | Show date on/off | [below](#clock) |
| 5 | Motion effects | Full or Reduced | [below](#motion-effects) |
| 6 | Hidden apps | List of hidden apps to unhide | [below](#hidden-apps) |
| 7 | Screensaver *(not on Fire TV)* | One row, OK steps through Animation (clock over the weather sky) / Solid background (clock on plain dark) / Device default (the TV's own screensaver; the default). Shown on the Shield and any other Android TV; hidden only on Fire TV, where HomeDeck never touches the screensaver | [screensaver-and-scope.md](screensaver-and-scope.md) |
| 8 | Home button | Status and setup steps for this TV | [home-button.md](home-button.md) |
| 9 | Amazon home *(Fire TV only)* | Opens Amazon's home screen and pauses the Home catcher for 2 minutes. Hidden on the Shield | [home-button.md](home-button.md#amazon-home-escape) |
| 10 | About | Name, version, licences, credits | [below](#about) |

- Every change takes effect straight away. There is no Save button. Changes are written to the
  TV's storage a fifth of a second after the last change (so holding Left / Right on the dim
  slider writes once), and at once whenever HomeDeck leaves the screen.
- When HomeDeck comes back to the front (for example from the TV's own screensaver settings), the
  Home button and Screensaver statuses are checked again.

## Theme

Added in 1.5.0. Which sky the home screen shows; one row, OK steps through:

- **Auto** (the default): Christmas Wonderland in December and January (from midnight on 1 December to
  midnight on 1 February, local time), the original weather sky the rest of the year. It changes on
  the minute, with no restart.
- **Original:** the original weather sky all year.
- **Christmas:** Christmas Wonderland all year.

The row's line underneath says what the choice does. Settings and first run keep their wallpaper;
the Shield screensaver keeps the original sky. See [home-screen.md](home-screen.md#christmas-wonderland-150).

## Clock

- **Show date** (on/off switch, default on). When off, only the time shows in the corner.
- The time is always 12-hour with AM/PM. There is no 24-hour option. The pane says so:
  "The time is always shown 12-hour with AM/PM, for example 3:30 PM."

## Motion effects

- One row, **Motion effects**, showing **Full** or **Reduced**. OK switches between them.
- Until the user picks one, the TV's usual setting is used: **Full on every TV** (the Fire TV
  default changed from Reduced to Full in 1.1.1). While that is the case the row says
  "The usual setting for this TV". Once picked, the choice is kept.
- The pane explains both:
  - Full: the highlight glides between tiles, a light sweeps across the chosen tile, the
    weather sky moves (clouds, birds, rain or snow) and the home screen fades in.
  - Reduced: only the highlighted tile grows; the sky is a still picture. Smoother on slower TVs.
  - (Wording changed in 1.1.0, when the weather sky replaced the moving wallpaper and the glow.)
- A last line names the usual setting for this TV, e.g. "Usual setting for Fire TV: Full."
- What each effect looks like: [home-screen.md → Motion effects](home-screen.md#motion-effects).

## Hidden apps

- Lists every app hidden from the home screen, each with its picture and name, sorted by name.
  Each row says "Press OK to show it again".
- OK on an app unhides it. It goes back to the end of the grid and a 4-second message says
  "<app> is back on the home screen."
- Empty state: "No hidden apps. Hide an app from its options menu (long-press OK)."

## About

| Line | Text |
|---|---|
| App name | HomeDeck |
| Version | "Version 1.0.0 (build 1)" — the build number goes up with every build |
| Device | "Running on NVIDIA Shield" / "Running on Fire TV" (as detected) |
| What it sends | "A home screen for your TV. Sends nothing anywhere except the weather request." |
| Licence | "Free software under the GNU GPL 3, with no warranty." |
| Source code | "Source: github.com/loombits/homedeck-tv" |
| Weather data | "Weather data by Open-Meteo.com (CC BY 4.0)" (required credit) |
| Ideas | "Layout ideas from cleanyourtv by Gathin23 (MIT licence)" |
| Font | "Font: Inter, SIL Open Font License 1.1" |
| Wallpapers | "Built-in wallpapers are drawn by HomeDeck itself." (no bundled photos, so no photo credits) |
| Open-source licences | OK opens the full list of software licences used by the app |

- Nothing in About can be changed; it is for reading only.

## Sources

- Open-Meteo licence and attribution: <https://open-meteo.com/en/license>
- cleanyourtv (MIT): <https://github.com/Gathin23/cleanyourtv>
