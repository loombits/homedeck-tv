# Wallpaper

[Back to index](../functional.md) · Reached from [Settings](settings.md) → Wallpaper

Since 1.1.0 the wallpaper and dim level show behind Settings and the first-run screens; the home
screen shows the [weather sky](home-screen.md#weather-sky-110) instead. The pane's first line says
so: "Shown behind Settings and the first-run screens. The home screen shows the weather sky."
No setting was added to bring the wallpaper back on Home.

## Options

| Option | What it does |
|---|---|
| **Built-in wallpapers** | A sideways strip of 7 preview tiles. Left / Right move, OK sets one at once. The current one is marked |
| **Pick from TV storage** | Opens the storage picker (below). The line under it says "Pictures and Download folders", or "Now showing a picture from TV storage" when a picked picture is in use |
| **Dim level** | Slider from 0% to 80%, in steps of 10%, shown as "40%" plus an 8-step bar (filled steps in the accent blue, empty ones in tile grey). Left / Right change it. The wallpaper behind the Settings screen changes live so the effect can be seen. Default 40% |

### Built-in set

| Name | Look |
|---|---|
| Midnight | Dark navy gradient (the default on first run) |
| Deep teal | Dark teal gradient |
| Plum | Dark purple gradient |
| Ember | Dark warm-brown gradient |
| Aurora | Dark base with soft green and violet patches of colour |
| Dusk | Dark base with soft orange and blue patches |
| Nebula | Dark base with soft pink, blue and purple patches |

- All seven are drawn by HomeDeck itself; no photos ship with the app. Why: no download size and
  no picture licences to credit. About says "Built-in wallpapers are drawn by HomeDeck itself".
- Choosing a built-in wallpaper deletes HomeDeck's copy of any picked picture.
- Dimming keeps text and tiles readable on bright pictures.
- With Motion effects on Full, the home-screen wallpaper slowly zooms and drifts; see
  [home-screen.md → Motion effects](home-screen.md#motion-effects).

## Storage picker

- **Why it exists:** Fire TV has no system "choose a file" screen, so HomeDeck has its own.
- **Looks in:** the TV's **Pictures** and **Download** folders (including their sub-folders), up
  to the newest 500 pictures.
- **First time only:** the TV asks for permission to read photos. If the user says no, the picker
  shows "HomeDeck needs permission to see your pictures" with a "Try again" button (OK asks again).
- **Layout:** a grid of thumbnails, 4 per row, newest first, with the file name under each.
  The highlighted one grows slightly and gets a white outline.
- **Remote:** arrows move, OK chooses, Back returns to Wallpaper without changing anything.
- **After choosing:** HomeDeck keeps its own copy of the picture, so deleting the original later
  does not break the wallpaper. The copy is turned upright (using the photo's own rotation
  information) and shrunk to fit 1920 × 1080.
- Picture types: JPEG, PNG, WebP.

| State | What the user sees |
|---|---|
| No pictures found | "No pictures found in Pictures or Download. Copy a picture to the TV (for example with a file-sending app), then try again." |
| Picture cannot be opened | "Couldn't use that picture. Try another one." Wallpaper stays as it was |
| Saved wallpaper file missing or damaged on start | The first built-in gradient is used instead; no error shown |

- **Tip shown in the picker (Fire TV only):** "Tip: apps such as "Send Files to TV" can copy
  pictures from a phone into Download." On other TVs the line just says "From the Pictures and
  Download folders."
