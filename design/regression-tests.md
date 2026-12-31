# HomeDeck — Regression tests

Run the whole list before every feature build (minor or major version); patch builds run the
cases for the area they touch. Add a case whenever a feature or a bug fix lands.

- **Automated:** `flutter test` in `app/` (231 Dart tests), `gradlew :app:testDebugUnitTest`
  (47 Kotlin tests), Pester for `tools/` (73). Test names below are `file: "title"`
  (Dart files under `app/test/`, Kotlin under `app/android/app/src/test/kotlin/com/loombits/homedeck/`).
- **Manual (needs the TV):** walked on the NVIDIA Shield and/or Fire TV Stick 4K; reported as
  "to check on a TV".
- Current as of 1.5.0.

## A. First run

| # | Steps | Expected | Test |
|---|---|---|---|
| A1 | Fresh install, open HomeDeck; Next through the pages, Skip on Home button and Weather | Five pages, shown once; the last opens Home; never shown again | `widgets/first_run_test.dart: "shows the five pages once; skipping set-up and weather opens the home screen"` |
| A2 | On page 1 press Back | Steps end for good, Home opens | `widgets/first_run_test.dart: "Back on the first page leaves the steps for good"` |
| A3 | On a later page press Back | Previous page; Your TV page names the Shield | `widgets/first_run_test.dart: "Back on a later page goes to the previous one; an NVIDIA Shield is recognised"` |
| A4 | Page 4, Type your city, pick a place | Weather turns on, page 5 shows | `widgets/first_run_test.dart: "picking a city on the weather page turns weather on and moves on"` |
| A5 | First start with many apps | Every app listed alphabetically in the grid; HomeDeck not listed | `domain/order_merger_test.dart: "first start lists every app alphabetically by label in the grid"`, `"never lists HomeDeck itself"` |

## B. Home screen navigation

| # | Steps | Expected | Test |
|---|---|---|---|
| B1 | Open Home; Left / Right along the dock | Starts on the first dock tile; stops at the ends; gear is last | `widgets/home_screen_test.dart: "starts on the first dock tile; left/right stop at the ends; the gear is last"` |
| B2 | Down from the dock, move, Up; then Down and Back | Grid slides up in the same column; Up / Back return to the dock tile; grid slides down | `widgets/home_screen_test.dart: "dock <-> grid keeps the column; Back closes the grid"` |
| B3 | From the gear press Down, then Up | Goes to the gear's column, comes back to the gear | `widgets/home_screen_test.dart: "from the gear, Down goes to its column and Up comes back to the gear"` |
| B4 | Grid edges; short last row | No wrap; Down into a shorter row goes to its last tile | `features/grid_navigation_test.dart: "grid: edges do not wrap"`, `"grid: down into a shorter last row goes to its last tile"` |
| B5 | Up from the dock; then Down; repeat with Back | Clock corner highlighted (3 px outline); Down and Back return to the same tile | `widgets/home_screen_test.dart: "Up from the dock highlights the clock; Down and Back return to the same tile"` |
| B6 | OK on the clock corner; Back. OK on the gear; Back | HomeDeck Settings opens both times; Back returns | `widgets/home_screen_test.dart: "OK on the clock and on the gear opens Settings; Back returns"` |
| B7 | Long dock and grid; move right / down to the end | Highlighted tile always inside the safe margins | `widgets/home_screen_test.dart: "dock and grid scroll so the highlighted tile stays inside the safe margins"` |
| B8 | Hold an arrow key | Highlight moves at once, tile after tile, no lag | `widgets/home_screen_test.dart: "a held arrow key moves focus at once without the scale animation"` |
| B9 | Empty dock | Starts on the first grid tile; hint line shows | `widgets/home_screen_test.dart: "empty dock: starts on the first grid tile and shows the hint"` |
| B10 | App list cannot be read; press OK | Retry message; OK tries again | `widgets/home_screen_test.dart: "app list failure shows a retry message; OK tries again"` |
| B11 | Install / uninstall an app while Home is open | Highlight stays on the same app, or the tile that took its place | `widgets/home_screen_test.dart: "focus stays on the same app across installs and uninstalls"` |
| B12 | Look at Home on a 55"+ TV from the sofa | Text readable, one clear highlight, nothing cut off by overscan | manual (needs the TV) |

## C. TV settings button (1.3.0)

| # | Steps | Expected | Test |
|---|---|---|---|
| C1 | Open Home | Round settings button left of the clock corner | `widgets/tv_settings_shortcut_test.dart: "TvSettingsButton is shown on the home screen"` |
| C2 | Up from the dock, then Left | TV settings button highlighted (3 px white outline) | `widgets/tv_settings_shortcut_test.dart: "Up then Left highlights the TV settings button"` |
| C3 | Press OK on it | The TV's own Android Settings open; HomeDeck Settings do not | `widgets/tv_settings_shortcut_test.dart: "OK on TV settings calls openSystemSettings once and does not open SettingsScreen"` |
| C4 | OK on a TV with no settings screen | Toast "Not available on this TV" | `widgets/tv_settings_shortcut_test.dart: "a false answer shows Not available on this TV"` |
| C5 | On the button press Right | Back to the clock corner | `widgets/tv_settings_shortcut_test.dart: "Right from TV settings returns to the clock"` |
| C6 | On the button press Down | Back to the dock tile Up was pressed from | `widgets/tv_settings_shortcut_test.dart: "Down from TV settings returns to the dock tile"` |
| C7 | On the button press Back | Back to the dock tile Up was pressed from | `widgets/tv_settings_shortcut_test.dart: "Back from TV settings returns to the dock tile"` |
| C8 | On the button press Up, Left, Menu, long-press OK | Nothing happens | manual (no automated test found) |
| C9 | Open the grid | Button slides away with the shelf and clock | manual (no automated test found) |
| C10 | Shield and Fire TV: OK on the button; then Back or Home | Real Android / Fire OS Settings open; Home returns to HomeDeck | manual (needs the TV) |
| C11 | Screen reader (TalkBack / VoiceView) on the button | Reads "TV settings" | manual (needs the TV) |

## D. Opening apps

| # | Steps | Expected | Test |
|---|---|---|---|
| D1 | OK on a tile; make a launch fail | App opens; a failed launch shows "Couldn't open <app name>" | `widgets/home_screen_test.dart: "OK opens the app; a failed launch shows a message"` |
| D2 | Open an app, then press Home / Back to return | The tile that opened it stays highlighted | manual (needs the TV) |
| D3 | Banners and icons | Wide banner fills the tile; square art shows icon + name | `data/apps_repository_test.dart: "a wide banner is used; a square one falls back to the icon"` |

## E. App options and Move mode

| # | Steps | Expected | Test |
|---|---|---|---|
| E1 | Long-press OK on a tile; Back | Options menu for that app; Back closes it doing nothing | `widgets/app_options_test.dart: "long-press OK opens the menu for that app; Back closes it without doing anything"` |
| E2 | Hold OK on a remote that repeats before 0.6 s | Menu opens, not the app | `widgets/app_options_test.dart: "a held OK that the remote repeats before 0.6 s still opens the menu, not the app"` |
| E3 | Menu key on a system app and a normal app | Menu opens; Uninstall only for non-system apps | `widgets/app_options_test.dart: "Menu key opens the menu; Uninstall is offered only for apps that are not system apps"` |
| E4 | Long-press the gear | No options menu | `widgets/app_options_test.dart: "the gear has no options menu"` |
| E5 | App info on a TV without it; Uninstall | Message for missing App info; Uninstall asks the TV | `widgets/app_options_test.dart: "App info that the TV does not offer shows a message; Uninstall asks the TV"` |
| E6 | Move: pick up, move along the dock, OK | Order saved | `widgets/move_mode_test.dart: "pick up, move along the dock, drop with OK: order saved"` |
| E7 | Move from the dock into the grid, drop with Back | Tile moved and saved | `widgets/move_mode_test.dart: "move from the dock into the grid and back down a row, drop with Back"` |
| E8 | Move up into a full dock | Refused with a message | `widgets/move_mode_test.dart: "moving up into a full dock is refused with a message"` |
| E9 | Press Home during Move | Tile dropped, saved, dock highlighted | `widgets/move_mode_test.dart: "Home drops the tile, saves, and highlights the dock"` |
| E10 | Uninstall a real app from the menu | TV's uninstall prompt; tile disappears after | manual (needs the TV) |

## F. Favourites

| # | Steps | Expected | Test |
|---|---|---|---|
| F1 | Add to favourites from the grid | App pinned at the end of the dock; highlight stays in the grid | `widgets/app_options_test.dart: "Add to favourites pins the app; the highlight stays in the grid"` |
| F2 | Dock has 8 apps; open options on a grid app | "Add to favourites" greyed with the reason | `widgets/app_options_test.dart: "Add to favourites is greyed out with a reason when the dock is full"` |
| F3 | Pin / unpin rules | Pin limit 8; unpin goes to the end of the grid | `domain/layout_state_test.dart: "pin does nothing when the dock already has 8 apps"`, `"unpin moves an app to the end of the grid"` |

## G. Hide and unhide

| # | Steps | Expected | Test |
|---|---|---|---|
| G1 | Options → Hide | Tile removed, confirmation shown | `widgets/app_options_test.dart: "Hide removes the tile and confirms"` |
| G2 | Settings → Hidden apps → OK on an app | Unhidden, back at the end of the grid, message shown | `widgets/settings_screen_test.dart: "Hidden apps: OK unhides and says so"`, `domain/layout_state_test.dart: "unhide puts a hidden app back at the end of the grid"` |

## H. Settings and About

| # | Steps | Expected | Test |
|---|---|---|---|
| H1 | Shield: open Settings | Screensaver section shown; Amazon home not | `widgets/settings_screen_test.dart: "Shield: Screensaver section is there, Amazon home is not"` |
| H2 | Fire TV: open Settings | No Screensaver section; Amazon home shown | `widgets/settings_screen_test.dart: "Fire TV: no Screensaver section, Amazon home is there"` |
| H3 | Clock → Show date; Motion effects → OK | Switches save at once | `widgets/settings_screen_test.dart: "Clock and Motion effects switches save at once"` |
| H4 | Motion effects Reduced | No glide frame, sheen, moving sky or entrance | `widgets/effects_test.dart: "no frame, sheen, moving sky or entrance; tiles draw their own outline"` |
| H5 | Fire TV: choose Full | Effects turn on | `widgets/effects_test.dart: "choosing Full in Settings on a Fire TV turns the effects on"` |
| H6 | Settings → About | "Version x.y.z (build n)" shown; matches the APK file name | `widgets/home_screen_test.dart: "OK on the clock and on the gear opens Settings; Back returns"` (checks the version line); APK name: manual |
| H7 | Change settings, leave HomeDeck | Pending layout and settings written | `widgets/effects_test.dart: "pending layout and settings are written when HomeDeck leaves the front"` |
| H8 | Damaged settings / layout files | Defaults load | `data/settings_store_test.dart: "missing, corrupt or newer files load the defaults"`, `data/layout_store_test.dart: "corrupt JSON loads the default layout"` |

## I. Wallpaper

| # | Steps | Expected | Test |
|---|---|---|---|
| I1 | Settings → Wallpaper: pick a built-in, change dim; Back twice | Live change; Back leaves the pane, then Settings | `widgets/settings_screen_test.dart: "Wallpaper: pick a built-in, change the dim level; Back leaves the pane then Settings"` |
| I2 | Pick from TV storage | Picture copied and used | `widgets/settings_screen_test.dart: "Wallpaper: a picture from TV storage is copied and used"` |
| I3 | Dim track | 12 px segments, filled ones in the accent colour | `widgets/dim_track_test.dart: "Dim track: every segment is drawn 12 px tall, the filled ones in the accent colour"` |
| I4 | Real photo from the TV's Pictures / Download folder | Permission asked, picture shows behind Settings | manual (needs the TV) |

## J. Weather and weather sky

| # | Steps | Expected | Test |
|---|---|---|---|
| J1 | Settings → Weather: type a city with the key grid, pick a place | Weather turns on | `widgets/settings_screen_test.dart: "Weather: type a city with the key grid, pick a place; weather turns on"` |
| J2 | City search without internet | Message shown | `widgets/settings_screen_test.dart: "City search without internet shows the message"` |
| J3 | Home shows | Corner shows the fetched weather | `widgets/effects_test.dart: "the corner shows the weather fetched when the home screen appears"` |
| J4 | Go offline | Earlier reading stays with "updated 3:30 PM" | `widgets/effects_test.dart: "offline: the earlier reading stays with its \"updated\" time"` |
| J5 | Weather off | Spot empty | `widgets/effects_test.dart: "weather off: the spot stays empty"` |
| J6 | Refresh timing | Fetched only when older than 30 minutes; failure keeps the old reading | `data/weather_service_test.dart: "fetches only when older than 30 minutes; a failure keeps the old reading as stale"` |
| J7 | Requests | Only place and units, HTTPS only | `data/weather_service_test.dart: "sends only the place and units, over HTTPS, and saves the cache"`, `"httpsGet refuses plain HTTP"` |
| J8 | Sky on the Shield (Full) | Moves at 30 fps; stops under Settings, with the grid open and in the background | `widgets/weather_sky_test.dart: "Full (Shield): moves at 30 fps; stops under Settings, with the grid open and in the background"` |
| J9 | Sky on Fire TV | Light tier at 15 fps; slow frames step down to still | `widgets/weather_sky_test.dart: "moves at 15 fps on a baked backdrop; the full tier at 30"`, `"slow frames step down: full -> light tier -> still frame"` |
| J10 | Weather codes and times of day | Right scene; sunrise / sunset 45 minutes either side | `domain/sky_scene_test.dart: "every WMO group picks its sky"`, `"sunrise and sunset last 45 minutes either side"` |
| J11 | Top shelf | Highlighted app name; small 256 × 144 banner only for wide art | `widgets/weather_sky_test.dart: "shows the highlighted app name; no big banner or big icon"`, `"a wide banner shows small (256 x 144) above the name; a square icon is left out"` |
| J12 | Watch the sky on both TVs for a few minutes, wake from the screensaver | Smooth, no freeze, no white flash | manual (needs the TV) |
| J13 | Birds in the sky (1.4.0) | All six characters take turns; no dot or sliver beside any bird | `features/sky_test.dart: "birds fly from both sides..."`, `"every bird fills its sheet cell but keeps clear of the edges..."`; look on the TV: manual |

## J2. Theme and Christmas Wonderland (1.5.0)

| # | Steps | Expected | Test |
|---|---|---|---|
| X1 | Theme Auto through the year | Christmas Wonderland from 1 Dec 00:00 to 31 Jan 23:59, the original sky otherwise | `domain/home_theme_test.dart: "Auto: Christmas Wonderland from 1 December to 31 January, the original sky the rest of the year"` |
| X2 | Settings → Theme, OK three times | Auto → Original → Christmas → Auto; saved at once; Home sky changes at once | `widgets/settings_screen_test.dart: "Theme: OK steps Auto, Original, Christmas and saves at once"`, `widgets/christmas_sky_test.dart: "switching the theme in Settings changes the home sky at once"` |
| X3 | Old settings file (no `theme` key), unknown value | Reads as Auto | `domain/home_theme_test.dart: "defaults to Auto..."`, `"saves and reads back; an unknown value reads as Auto"` |
| X4 | Every weather, day / golden hour / night | No clouds when clear; half the clouds otherwise; clouds white or grey only; birds by day only, Santa by night only; northern lights on clear nights; sun rays and glints only on clear-ish skies | `features/christmas_test.dart` (all), `widgets/christmas_sky_test.dart: "every scene draws without errors at several moments"` |
| X5 | Christmas theme, Full motion | Loads after 1 s and moves; still with the grid open; frees pictures in the background and reloads on return; a bad picture leaves the plain sky | `widgets/christmas_sky_test.dart: "Theme Christmas: Home shows Christmas Wonderland, which loads and moves"`, `"the grid open holds it still..."`, `"a picture that fails to load..."` |
| X6 | Reduced motion | One still frame, nothing scheduled | `widgets/christmas_sky_test.dart: "Reduced motion: a still frame, nothing scheduled"` |
| X8 | Clock corner and gear over bright clouds, both themes (1.5.2) | Clock, date, weather and gear white on a soft dark panel; 4.5:1 or better over a white cloud | `widgets/corner_contrast_test.dart` (both tests) |
| X9 | Christmas clouds and the frame (1.5.2) | Clouds pass behind the holly and lanterns; storm and rain clouds darker than overcast, lighter than 1.5.0; the scene loads without the frame picture too | `widgets/christmas_sky_test.dart: "the holly and lantern frame loads with the picture and is drawn over the clouds"`, `"without the frame picture the scene still loads..."`, `features/christmas_test.dart: "clouds are white or neutral grey only..."` |
| X10 | Shield screensaver with Theme Christmas, or Auto in December and January (1.5.2) | Christmas Wonderland fills the screen (no zoom, no dark band at the bottom); Theme Original keeps the original sky grown 1.2x | `widgets/screensaver_sky_test.dart: "follows Settings → Theme: Christmas fills the screen without the 1.2x zoom"`, `"Auto is Christmas in December and January and the original sky otherwise"`, `"the theme choice reaches the screensaver"`, `widgets/christmas_sky_test.dart: "Home keeps the plain band below the hills; the screensaver fills the screen"` |
| X11 | Christmas night (1.5.3) | Santa's team flies one smooth arc, leaning gently; the reins between sleigh and reindeer stay joined; it passes behind the holly and lanterns | `features/christmas_test.dart: "Santa flies one smooth arc with no corner, leaning gently with it"`; reins: watch on the TV |
| X13 | Santa gallops (1.5.4) | The reindeer's legs stretch and gather, each reindeer a little after the one ahead; no gap in any rein | `features/christmas_test.dart: "the galloping team bends without tearing: the sleigh is still and the reins stay joined"`; look: watch at night |
| X12 | Shield screensaver over the sky (1.5.3) | Date and weather white on a 55% dark panel, readable over the bright village | manual (needs the TV) |
| X7 | Watch Christmas Wonderland on the Shield and Fire TV for a few minutes in a few weathers | Smooth; birds flap then glide with open wings; Santa gallops across at night; picture stays still; logcat `HomeDeck christmas:` shows no step down on the Shield | manual (needs the TV) |

## K. Home button

| # | Steps | Expected | Test |
|---|---|---|---|
| K1 | Home while Home is on screen | Closes Settings and the grid; last dock tile highlighted | `widgets/home_screen_test.dart: "Home closes Settings and the grid and highlights the last dock tile"` |
| K2 | Home press tracking | A Home press on screen counts; coming back from an app does not | `HomePressTrackerTest.kt: homeWhileOnScreenIsAHomePressEvenThoughTheActivityWasPaused, comingBackFromAnotherAppIsNotAHomePress` |
| K3 | Fire TV catcher rules | Off / paused / within 1.5 s → no launch; only Amazon's home counts | `CatcherGateTest.kt` (11 tests, e.g. disabledNeverLaunches, onlyAmazonsHomeScreenCounts) |
| K4 | Fire TV: Settings → Home button before setup | Catcher switch greyed until set up | `widgets/settings_screen_test.dart: "Home button on Fire TV: catcher switch greyed until set up"` |
| K5 | Shield: run `setup-shield.ps1`, press Home | HomeDeck opens (pick Always if asked); Settings says "HomeDeck is your home screen" | manual (needs the TV) |
| K6 | Fire TV: run `setup-firetv.ps1`, press Home | Amazon home flashes, then HomeDeck appears with the dock highlighted | manual (needs the TV) |
| K7 | Fire TV: Settings → Amazon home; press Home within 2 minutes, then after | Amazon home stays for 2 minutes; then Home returns to HomeDeck | manual (needs the TV) |
| K8 | Run the restore scripts | Stock home screen back; screensaver / accessibility cleaned up | manual (needs the TV); scripts: Pester tests in `tools/` |

## L. Screensaver

| # | Steps | Expected | Test |
|---|---|---|---|
| L1 | Fire TV: every Settings pane | No screensaver choice anywhere; screensaver never touched | `widgets/settings_screen_test.dart: "Fire TV: no screensaver choice in any pane, and the screensaver is never touched"` |
| L2 | Shield: Settings → Screensaver, OK through the choices | Animation turns it on (remembers the previous); Solid only changes the look; Device default puts it back | `widgets/settings_screen_test.dart: "Screensaver: Animation remembers the previous one; Solid only changes the look; Device default puts it back"` |
| L3 | Without the permission | Note first, then the TV's settings; on a TV with no list, stays off and says why | `widgets/settings_screen_test.dart: "Screensaver without the permission: a note first, then the TV settings"`, `"Screensaver without the permission on a TV with no screensaver list: stays off and says why"` |
| L4 | Switcher on Android side | Saves / restores the previous screensaver | `ScreensaverSwitcherTest.kt` (17 tests, e.g. offRestoresPrevious) |
| L5 | Screensaver sky | Full-screen sky without the Home shade; still with Reduced | `widgets/screensaver_sky_test.dart: "full screen sky at the full tier, without the home shade, and it moves"`, `"a still frame with Motion effects Reduced or animations off"` |
| L6 | Shield: let the TV idle with Animation chosen; press a key | Clock screensaver starts on the TV's timer; moves every minute; any key wakes to the previous screen | manual (needs the TV) |
| L7 | Fire TV: let it idle | Amazon Photos screensaver starts as before | manual (needs the TV) |
