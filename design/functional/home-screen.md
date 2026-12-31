# Home screen

[Back to index](../functional.md)

The screen HomeDeck opens on, and the one the Home button returns to. Sizes, colours and the
visual effects are set out in [design-guidelines.md](../design-guidelines.md).

## Layout (top to bottom, 1080p)

| Area | What it shows |
|---|---|
| **Weather sky** (1.1.0) | Fills the whole screen behind everything: a painted landscape of rolling striped hills, a sea strip, clouds, sun or moon and small round birds that follows the real weather and time of day (see [Weather sky](#weather-sky-110)). A fixed shade on top keeps text readable: dark behind the clock corner, behind the app name, and from the hills down to the plain dark background behind the dock and grid. The chosen [wallpaper](wallpaper.md) no longer shows on Home; it is still the background of Settings and the first-run screens |
| **Top-right corner** | Clock ("3:30 PM"), date below it ("Tue, 20 Oct"), current weather (small icon + temperature, e.g. "24°C"). Just left of it: the [TV settings button](#tv-settings-button-130) |
| **Top shelf** | The sky's upper area. Bottom-left, just above the dock: the highlighted app's small banner (256 × 144, only if the app has a wide banner) with its name below it (48 px, white with a soft shadow) |
| **Favourites dock** | One row of up to 8 pinned apps, below the top shelf. A gear tile for Settings sits at the end of this row. 5 tiles fit on screen; the row scrolls sideways as focus moves, so the focused tile is always fully visible inside the safe margins. A faint fade at the right edge shows more tiles are off screen |
| **App grid** | Hidden at first, with its first row peeking in at the bottom. Press Down from the dock and everything slides up so the dock sits at the top, showing every other visible app as tiles, 5 per row |

### Tiles

- **Size:** 304 × 171 design pixels (16:9) with 32 px gaps. This is slightly smaller than the
  320 × 180 first planned, so that exactly 5 tiles per row, plus room for the enlarged highlighted
  tile and its outline at both ends, fit inside the 1,728 px safe width.
- **Apps with a wide banner** (most TV apps): the banner fills the tile.
- **Apps without a wide banner** (phone-style apps, some Fire TV apps): the app's icon in the
  centre with its name underneath, on a plain dark tile of the same size.
- All tiles in the dock and grid are the same size, so rows line up.
- The highlighted tile grows to 1.1 times its size, with a white outline and a soft shadow. Other
  tiles are slightly darkened.
- While a tile's picture is loading it shows the app name on a plain dark tile; the picture then
  fades in.

### Top shelf details

- Updates as soon as the highlight moves to another tile.
- 1.1.0: the big banner, the big icon and the coloured glow are gone; the sky is the picture now.
- If the app has no wide banner, only its name shows (no icon).
- When the highlight is on the Settings gear, the top shelf shows "Settings" (name only).
- When the grid is open the shelf slides away with the clock, and the sky behind the grid is
  darkened (60%) so the rows stay calm and readable.

### Weather sky (1.1.0)

Look: soft paper hills under a changing sky, all artwork
our own. Three layers of rolling hills with wide diagonal bands in 4-colour palettes, a thin dark
outline along each hilltop, bushes and small lollipop trees, a soft cloud bank on the horizon, a sea
strip between the near islands, flat two-tone clouds, a flat sun or moon, paper grain and a light
vignette.

- **Weather:** clear, partly cloudy, overcast, fog, rain (drizzle shows half the drops, heavy rain
  30% more), snow (pale hills with white caps, falling flakes) and thunderstorm (dark sky, heavier
  rain, a soft glow inside the clouds at most twice every 11 s; never a white flash). Codes are in
  [Weather](weather.md#weather-sky).
- **Time of day:** sunrise and sunset scenes from 45 minutes before to 45 minutes after the event
  (peach and pink, or red, orange and plum), day, and night (deep blue with stars and the moon in its
  real phase, worked out from the date).
- **No weather** (weather off, no city, offline for over 3 hours): the clear sky for the time of day.
- **Birds** (new characters in 1.4.0): six round, big-eyed birds, each with its own colours, head feathers,
  tail and markings: Ember (red-orange, golden curl), Lagoon (teal, yellow face), Plum (purple, pink
  scalloped chest, ribbon tail), Sunny (yellow with stripes), Midnight (deep blue with pale dots) and
  Toco (dark toucan, big striped beak). They fly in from both sides, flap for about a second then glide, some swooping towards the hills. They stay below the clock and above the tiles.
  Up to 5 on clear or partly cloudy skies (also at sunrise and sunset), 3 when overcast, 2 in rain,
  snow or fog, none in a storm or at night.
- **Movement** (Full motion): hills drift at 1-4 px/s, clouds at 3-12 px/s, birds cross in 30-45 s.
  Redrawn 30 times a second; nothing bounces or flashes. A new scene (new weather, or crossing
  sunrise/sunset) fades in over 2 seconds.
- **Reduced motion** (picked in Settings, or Android "Remove animations"): one still picture of the
  current scene, birds frozen in place; it changes only when the weather or the time of day does.
- **Showing up:** right after HomeDeck starts or comes back from another app, the sky shows its plain
  colours for about a second, then the full picture fades in (the picture is drawn after the opening
  animation so it never stutters). A new weather scene appears the same way, about a second after it
  is known; the old one stays until then. Changes that arrive while Settings or another app is open
  are drawn when Home shows again.
- **Landscape:** the hills, bushes and trees keep their shape when the weather or time of day changes;
  only their colours change. South of the equator the moon is lit on the other side.
- **Fire TV:** a lighter sky. The landscape (sky, stars, sun or moon, hills, sea, fog) is a still
  picture; only the nearest cloud layer drifts in front of the sky and behind the hills, with the
  birds, rain (half the drops), snow (half the flakes) and lightning on top, at 15 frames a second
  instead of 30. Why: the Fire TV Stick 4K's graphics chip managed only about 17 frames a second
  redrawing every moving layer and dropped to a still picture after a few seconds. With Reduced
  motion the Fire TV still picture shows this lighter sky (one cloud layer).
  Any TV whose frames turn out slow switches to the lighter sky by itself, and if it is still slow,
  to a still picture. 1.2.1: the first 2 seconds after a new scene, after coming back to Home or
  after closing Settings are not judged (waking from the screensaver used to freeze the sky for good),
  and coming back or closing Settings gives the full sky another chance. The sky now redraws only
  when it moves on (30 times a second, Fire TV 15), not 60.
- The sky stops whenever Settings, a menu or another app covers Home, during the screensaver, and
  while the app grid is open (it is darkened behind the grid).

### Christmas Wonderland (1.5.0)

The home screen's background in December and January (Settings → Theme, Auto), or all year when Theme is
Christmas. Paper-cut village pictures (made for HomeDeck with Google Gemini; one for day
and golden hour, one for night), still, with everything that moves drawn over them. Same inputs and
rules as the weather sky: the same weather and time of day, Full motion or a still frame, the light
tier on Fire TV, held still under Settings, with the grid open and in the background.

- **Weather:** the original sky's numbers for rain, snow, fog and storm glow, the grey veil of a
  cloudy sky, the darkening of rain and storms and the light lift of snow.
- **Clouds:** paper cut-outs (a puffy front sheet, a darker sheet behind, a scalloped grey
  underside, a soft shadow), drifting across. None on a clear sky; half as many as the original
  sky otherwise (partly cloudy 3, overcast 5, rain 6, storm 6, snow 3, fog 1). Colours are white or
  neutral grey only: white on partly cloudy and snowy skies (a little dimmer at night), near-white
  when overcast or foggy, light grey in rain, mid grey in a storm. Never pink or blue. The day
  picture's own painted clouds were taken out, so a clear sky is clear.
- **Festive on grey days (1.5.2):** the clouds are smaller than the original sky's and pass behind
  the picture's frame (holly, pine, berries, lanterns, the gold arch), which is cut out of the
  picture and drawn over them with its own colours. The grey veil and storm darkening are lighter
  (40% and 55% of the original sky's), and the pictures were brightened, so the reds and greens stay
  strong: colour strength on cloudy, rainy and stormy days roughly doubled against 1.5.1.
- **Day and golden hour:** six paper birds (cardinal, goldfinch, bluebird, house sparrow, robin,
  chickadee) fly the original sky's paths (swoops, waves, nose tilted along the path) from both
  sides: 6 on clear or partly cloudy days, 3 overcast, 2 in rain, snow or fog, none in a storm.
  Their wings flap up and down, then they glide with wings open (never folded). On clear and partly
  cloudy days slow sun rays turn behind the sun and it glows. Sunrise and sunset add a warm glow.
- **Night:** Santa's sleigh and three reindeer cross the sky every 26 seconds on one smooth arc,
  leaning with it and rising and falling gently as one piece, so the reins stay joined; since 1.5.4 the team is one drawing that bends, so the legs gallop and the reindeer rise one after another (1.5.3; in
  1.5.0 each reindeer galloped on its own and the reins came apart). They fly behind the holly and
  lanterns, with a trail of golden sparks. No birds. Clear and partly cloudy nights add
  the northern lights and a shooting star every 13 s; stars twinkle.
- **The village, all the time:** coloured lights twinkle on the big tree and its star pulses, four
  lanterns flicker, six chimneys smoke, gold dust rises from the tree, three deer look up and graze,
  and the snow glints on clear and partly cloudy skies.
- **Reduced motion:** one still frame (the same 6 s moment as the weather sky).
- **Light tier** (Fire TV, or after slow frames): the colour layers are baked into the picture,
  only the nearest clouds drift, half the rain and snow.

### Clock, date and weather

- On a soft dark panel (black 55%, rounded, soft edge) with clock, date, weather icon and
  temperature all in white (1.5.2), so they read at 4.5:1 or better over the brightest cloud, in
  both themes. The TV settings button has the same dark circle behind a white gear.
- Clock updates every minute, exactly on the minute. 12-hour with AM/PM. With Motion effects on
  Full, the new time cross-fades in.
- Date can be turned off in [Settings → Clock](settings.md#clock).
- Weather can be turned off in [Settings → Weather](weather.md). When off, or if no weather has
  ever been fetched, the weather spot is simply empty (no error text).
- If the last fetch failed, or the reading is more than an hour old, a small "updated 3:30 PM"
  line appears under it (see [Weather](weather.md)).

### TV settings button (1.3.0)

A shortcut to the TV's own Android Settings (Wi-Fi, display, sound, accounts and so on).

- **Look:** a small round button (56 × 56) with a settings icon, in the top-right corner just left of
  the clock, date and weather (16 px gap), inside the safe margins.
- **Highlighted:** a 3 px white outline, the same as the clock corner.
- **Screen readers** call it "TV settings".
- **OK:** opens the TV's own Settings screen. HomeDeck's own [Settings](settings.md) are still
  reached from the clock corner and the dock gear.
- **If the TV has no such screen:** a short message "Not available on this TV".
- **Long-press OK / Menu:** nothing.
- **Grid open:** the button slides away with the top shelf and the clock.

## Remote controls

| Where the highlight is | Key | What happens |
|---|---|---|
| Dock | Left / Right | Moves along the dock. Stops at the ends (does not wrap round) |
| Dock | Down | Slides the app grid up and highlights the first tile of the grid's top row |
| Dock | Up | Highlights the clock corner (a soft outline round clock, date and weather). The top shelf itself cannot be selected |
| Clock corner | OK or Menu | Opens [Settings](settings.md) (a second way in, besides the gear tile) |
| Clock corner | Down or Back | Highlight returns to the dock tile it came from |
| Clock corner | Left | Highlights the [TV settings button](#tv-settings-button-130) |
| TV settings button | OK | Opens the TV's own Android Settings; "Not available on this TV" if there is none |
| TV settings button | Right | Highlight goes back to the clock corner |
| TV settings button | Down or Back | Highlight returns to the dock tile it came from (the one before Up was pressed) |
| TV settings button | Up / Left / Long-press OK / Menu | Nothing |
| Dock | OK | Opens the app |
| Dock | Long-press OK (held 0.6 s, or as soon as the remote starts repeating the key, whichever comes first) or Menu | Opens [App options](app-options-and-move.md) for that tile |
| Grid | Arrows | Moves tile by tile. The grid scrolls to keep the highlight on screen |
| Grid | Up from the top row | Highlight goes back to the dock (the dock tile nearest above); grid slides down |
| Grid | Back | Same as Up from the top row: back to the dock, grid slides down |
| Grid | OK / Long-press OK / Menu | Same as on the dock |
| Settings gear | OK | Opens [Settings](settings.md) |
| Anywhere on home | Back | Nothing, except closing the grid as above |
| Anywhere on home | Home | Closes any menu, slides the grid down, highlights the dock tile that was last highlighted |

- Long-press and Menu both open the same options menu, because the Shield remote has no Menu key
  and the Fire TV remote does.
- Why key-repeat counts as a hold: Android only repeats a key while it is held down, and some
  remotes send the release before 0.6 s even when the button is still held.
- Holding an arrow key moves the highlight straight away, tile after tile, without waiting for
  animations, so the highlight never falls behind.

## Motion effects

Set in [Settings → Motion effects](settings.md#motion-effects). Full is the usual setting on every TV
(Fire TV too since 1.1.1; there the sky uses the lighter version and drops to a still picture by
itself if frames get slow). Details and timings:
[design-guidelines.md](../design-guidelines.md).

| Effect | Full | Reduced |
|---|---|---|
| Highlighted tile grows | Yes | Yes |
| Gliding highlight: one white-edged glass frame slides from tile to tile (snaps while an arrow is held) | Yes | No (each tile draws its own outline) |
| Light sweep crosses a tile once when it is highlighted (not while an arrow is held) | Yes | No |
| Weather sky moves (hills, clouds, birds, rain, snow; 30 fps); stops while another screen or app covers the home screen | Yes | No (one still picture) |
| Shelf, dock and grid fade and rise in one after another on start and on every return to Home | Yes | No |
| Clock cross-fades each minute | Yes | No |

## Focus rules (where the highlight goes)

- **On start:** first dock tile. If the dock is empty, first grid tile, with the grid open.
- **After coming back from an app:** the tile that opened it stays highlighted. Only a Home press
  while the home screen itself is showing (no app opened in between) resets the highlight to the
  dock.
- **After an app is installed, updated or uninstalled while the home screen is open:** the
  highlight stays on the same app. If that app was the one uninstalled, it moves to the tile that
  took its place (or the one before it, if it was last).
- **Dock to grid and back:** HomeDeck remembers the column so Up and Down feel natural.

## States

| State | What the user sees |
|---|---|
| Normal | As above |
| Loading (first second after a cold start) | Wallpaper and clock appear first; tiles fade in as they load. Tiles without their picture yet show the app name on a dark tile |
| Dock empty | Dock row shows only the Settings gear and a faint hint: "Long-press an app and choose Add to favourites" |
| Grid empty (every app is in the dock or hidden) | Grid shows a single line: "All your apps are in the dock or hidden. Unhide apps in Settings." |
| An app will not open | Short message at the bottom for 4 seconds: "Couldn't open <app name>" |
| App list cannot be read at all | Message in the middle: "Couldn't load your apps. Press OK to try again." Settings gear still works |

## What is not shown

- HomeDeck itself never appears as a tile.
- Hidden apps never appear (see [Hidden apps](settings.md#hidden-apps)).
- No content rows, no "watch next", no adverts, no recommendations.
