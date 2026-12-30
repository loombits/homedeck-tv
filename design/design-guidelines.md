# HomeDeck — Design guidelines

UI rules every new or changed screen must follow. Check screens against this list in review.

- **Sources:** `app/lib/ui/hd_tokens.dart` (the
  values in code), `app/lib/ui/hd_theme.dart` (the one theme), and the built screens as described
  in [functional/](functional.md) and [technical/dart-modules.md](technical/dart-modules.md).
- **Where the code and this page differ, the code wins.** Use `HdTokens`; never type a raw
  colour or size into a screen.
- Current as of 1.3.0.

## 1. Canvas and scale

- Design every screen in **1920 × 1080 design px**. `TvCanvas` scales the whole app
  (`u = screen height / 1080`), so the token numbers are used as they are.
- No phone or tablet breakpoints. The same layout on 720p, 1080p and 4K.
- **Safe margins (overscan):** 96 px left and right, 54 px top and bottom
  (`HdTokens.marginH` / `marginV`). Safe width 1728 px.
- All text, tiles, buttons and focus outlines stay inside the margins. Only the sky, wallpaper and
  shades run to the screen edges.
- Rows keep **24 px** (`rowInset`) spare at both ends and above/below, so a focused tile at 1.1×
  with its outline still fits. (The plan said 16 px; the code uses 24.)
- A scrolling row or grid always scrolls the focused item fully inside the margins.

## 2. Themes

- **Dark only.** There is no light theme (a light screen glares in a dark room).
- One Material 3 `ThemeData` (`HdTheme.dark()`), explicit `ColorScheme`, no `fromSeed`.
- Material ripples, splashes, hover and focus colours are all off. HomeDeck draws its own focus.
- Screen changes are instant (no page transition animation).

## 3. Colours

| Token | Value | Use |
|---|---|---|
| `background` | `#0B0D10` | Screen background, text on a white focus pill |
| `tile` | `#1C1F24` | Plain tile (no banner, or picture still loading) |
| `panel` | `#16191E` at 92% | Settings right panel, options menu |
| `textPrimary` | `#FFFFFF` | Main text |
| `textSecondary` | `#B8BDC6` | Secondary lines, hints |
| `cornerScrim` | `#000000` at 55% | Soft panel behind the clock corner and circle behind the TV settings gear (1.5.2); their text and icons are white |
| `textDisabled` | `#6B717B` | Greyed-out rows |
| `focus` | `#FFFFFF` | Every focus outline and focus pill |
| `accent` | `#4C8DFF` | Only: switch "on", slider / dim track fill, ticks |
| `errorText` | `#FF8A80` | Error text |
| `unfocusedOverlay` | black 15% | Flat overlay on unfocused tiles |
| `menuBarrier` | black 60% | Behind the options menu |
| `glowFallback` | `#5A6B85` | Kept in tokens; the shelf glow was removed in 1.1.0 |

- Focus is always white. Never use the accent colour to show focus.
- Banners and the weather sky bring the colour; the UI stays neutral.
- Text over the sky or a wallpaper always sits on a fixed shade (Home: dark shade behind the
  clock, the app name and the rows; Settings: dim plus an extra 30% black).

## 4. Type

- Font **Inter** (bundled; Regular 400, Medium 500, SemiBold 600). Never downloaded at runtime.
- **Nothing smaller than 24 px.**

| Token | Size / weight | Use |
|---|---|---|
| `clock` | 56 SemiBold, tabular figures | Home clock |
| `shelfName` | 48 SemiBold | Highlighted app name on the top shelf |
| `title` | 40 SemiBold | Screen titles, first-run titles |
| `menuItem` | 30 Medium | Settings rows, menu items, dim % value |
| `body` / `bodySecondary` | 28 Regular | Body text, hints, toasts |
| `tileLabel` | 26 Medium | Name on icon-only tiles, date and weather line |
| `secondary` | 24 Regular, secondary colour | "updated 3:30 PM" and other secondary lines |

- Long names: one line with an ellipsis; never overflow.
- **Times:** always 12-hour with AM/PM ("3:30 PM", "10:30–11:00 AM"). No 24-hour option.

## 5. Sizes and spacing

| Item | Value |
|---|---|
| Tile | 304 × 171 (16:9), 32 px gaps, 5 per grid row |
| Icon on an icon-only tile | 96 px, centred, name below |
| Shelf banner | 256 × 144, radius 14, 18 px above the app name |
| Dock | Up to 8 tiles plus the gear; scrolls sideways; faint fade on the right when more are off screen |
| Clock corner | Right-aligned at the margins (96 from the right, 54 from the top) |
| TV settings button | 56 × 56 round, settings icon 32 px, 16 px left of the clock corner, same top margin |
| Settings | Left list 560 px wide, rows 72 px tall |
| Options menu | Centred panel 640 px wide |
| City keyboard | Keys 72 × 72, 12 px gaps; up to 5 result rows |
| Dim track | 10 steps, segments 12 px tall (plan: 600 px wide) |

- **Corner radii:** tiles 16, menus and panels 24, focus pills 14, toasts fully round. No other
  radii.

## 6. Focus style

- Exactly **one** highlighted item on screen at any time, visible from 3 m.
- **Tiles:** grow to 1.10× (150 ms easeOut), 4 px white outline 3 px outside the tile, fixed soft
  shadow faded in. Unfocused tiles get the flat 15% black overlay.
- **Full motion:** the outline is one white-edged glass frame that glides between tiles
  (180 ms easeOutCubic). Reduced: each tile draws its own outline.
- **Clock corner:** 3 px white outline, radius 24, round the whole block. The glide frame hides.
- **TV settings button:** 3 px white outline round the circle, the same as the clock corner.
- **Lists and menus** (Settings, options, first run, keyboard): the focused row is a white filled
  pill (radius 14) with `#0B0D10` text. Unfocused rows have no background.
- **Move mode:** the lifted tile keeps the white outline, shows a small arrows badge and wobbles
  (±1.2°) with no scale change.
- Greyed-out rows are skipped by Up / Down and show their reason underneath in secondary text.

## 7. Components

- **App tile:** banner if wide, else icon + name on a `tile` background. While loading: the name on
  a plain dark tile, then a 200 ms fade to the picture. No spinners on Home.
- **Gear tile:** last stop in the dock; opens HomeDeck Settings; no options menu.
- **Clock corner:** time, optional date, weather icon + temperature, "updated 3:30 PM" when stale.
  Focusable; OK opens HomeDeck Settings. Empty weather spot shows nothing (no error text).
- **TV settings button (1.3.0):** opens the TV's own Android Settings. Left of the clock corner; slides
  away with the shelf when the grid opens. Screen-reader name "TV settings". If the TV has no
  settings screen: toast "Not available on this TV".
- **Top shelf:** small banner (only when the art is wide) and the app name, bottom-left above the
  dock. Never text over a banner.
- **Toast:** bottom-centre pill, 54 px above the bottom margin, 28 Regular, shown 4 s, 200 ms fade.
- **Settings panes:** list left, options right on the `panel` colour. Switch rows show "On" / "Off"
  as text as well as colour. Every change takes effect at once (no Save button).
- **Options menu:** centred 640 px panel over a flat 60% black barrier (no blur).
- **First run:** one message per page, centred, 40 title and 28 body; the primary button is focused
  first; "1 of 5" under the buttons.

## 8. States every screen must cover

- Normal, focused and unfocused (preview both in a 1920 × 1080 frame).
- Loading: plain dark tiles with names; no spinners on Home.
- Empty: a short plain line saying what to do (e.g. "Long-press an app and choose Add to
  favourites").
- Error: a toast or a centred line in plain words ("Couldn't open <app name>", "Couldn't load your
  apps. Press OK to try again.").
- Greyed out: disabled colour plus a reason line.

## 9. Motion budget (set by the Fire TV Stick 4K)

- Animate **only transform and opacity**. At most 2 animations at the same moment.
- Never use `BackdropFilter` or blur. Never animate shadow blur, large `Opacity` areas or clip paths.
- `RepaintBoundary` round each tile, the shelf, the clock and the sky layers.
- **Held arrow key:** focus moves at once and the scale animation, glide and sheen are skipped.
- Timings in use:

| Motion | Time |
|---|---|
| Focus scale | 150 ms easeOut |
| Glide frame | 180 ms easeOutCubic (Full only) |
| Grid slide | 250 ms easeOutCubic |
| Tile picture / toast fade | 200 ms |
| Clock minute cross-fade | 250 ms (Full only) |
| Tile light sweep | 450 ms, once per focus (Full only) |
| Entrance (shelf, dock, grid) | 300 ms fade + 24 px rise, 60 ms apart (Full only) |
| Weather sky | 30 frames a second (Fire TV 15); new scene fades in over 2 s |
| Long-press | 0.6 s, or the remote's first key repeat |

- **Motion effects Reduced** (or Android "Remove animations"): only the focus scale stays; the sky
  is one still picture.
- Frames must stay under 16 ms in profile mode on the Fire TV Stick.

## 10. Accessibility

- Remote only: every action reachable with arrows, OK, Back, Home and Menu / long-press. No touch
  or mouse paths.
- Back always goes one step back; on Home it only closes the grid.
- White focus with an outline or pill, never colour alone. Switches show "On" / "Off" text.
- Text 24 px or larger, on a shade over any picture.
- Respect Reduced motion and Android "Remove animations".
- Icon-only controls get a screen-reader name (the TV settings button: "TV settings").
- Nothing flashes: lightning is a soft glow, at most twice every 11 s.

## Reviewer checklist

- [ ] Values come from `HdTokens`; no raw colours or sizes.
- [ ] Everything inside 96 / 54 px margins, including the focused outline.
- [ ] One highlight, white, visible from the sofa.
- [ ] No text under 24 px; Inter only; times 12-hour AM/PM.
- [ ] Loading, empty, error and greyed-out states present.
- [ ] Only transform / opacity animated; no blur; held-key rule respected; Reduced checked.
- [ ] Icon-only controls have a screen-reader name.
