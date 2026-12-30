# Screensaver and scope

[Back to index](../functional.md)

## Fire TV: never touch the screensaver

- On Fire TV, HomeDeck has **no screensaver** and the Screensaver section is not shown in Settings.
  (Other Android TVs are treated like the Shield and do get the section.)
- HomeDeck **never stops the TV's own screensaver** from starting. No screen keeps the TV awake,
  on either device.
- Why: many people use the Fire TV's Amazon Photos screensaver and want it to keep
  working exactly as before.

## Shield: HomeDeck clock screensaver (optional)

- **Off by default** (Device default: the TV's own screensaver). Picked in Settings → Screensaver
  (shown on the Shield only).
- **What it shows:**
  - Big clock, 12-hour with AM/PM ("3:30 PM").
  - Date under it (follows Settings → Clock → Show date).
  - Current weather (icon + temperature) if weather is on and a reading exists for the current
    city and units. Uses the last reading HomeDeck saved; the screensaver does not fetch weather
    itself. The icon is drawn from simple shapes in the same style as the home screen's.
  - Background, from the Settings → Screensaver choice:
    - **Animation** (1.2.0, the default look): the home screen's animated weather sky, full screen,
      for the last saved weather and the time of day (sunrise, sunset, night follow the clock). No
      lower shade and no tiles. It moves unless Settings → Motion effects is Reduced or the TV's
      animations are off (then a still picture). The clock block gets a soft text shadow and a faint
      dark panel just behind it (not a full-screen dim), so it stays readable on a bright daytime
      sky. If the sky cannot start, the clock shows on plain dark.
    - **Solid background:** plain dark, as before 1.2.0.
    - (1.2.0's Wallpaper background was dropped in 1.2.1.)
  - Same Inter font and colours as the home screen; the clock, date and weather sit in one
    right-aligned block.
- **Burn-in protection:** once a minute, exactly on the minute, the clock block glides to a new
  spot (over 2 seconds, fading slightly as it moves), at least 80 px from the last one and always
  fully on screen inside a 48 px margin.
- **Waking:** any remote key closes it and returns to what was on screen before.
- The TV decides *when* the screensaver starts (its own idle timer, set in the Shield's settings).

### Settings → Screensaver (Shield)

One row, **Screensaver** (1.2.1; it replaced the on/off switch and the Background row). OK steps
through:

| Choice | What it does |
|---|---|
| **Animation** | HomeDeck Clock is the TV's screensaver, over the moving weather sky |
| **Solid background** | HomeDeck Clock is the TV's screensaver, on plain dark |
| **Device default** (default) | HomeDeck is not the screensaver; the TV's own one runs (what Off did before) |

- Animation ↔ Solid background only changes the look (no system change). Moving to Device default
  turns HomeDeck's screensaver off; moving from it to Animation turns it on (below).
- The line under the row: "In use as the TV's screensaver", or "Not selected in the Shield's
  screensaver settings" when HomeDeck is chosen but the TV uses another one.
- **Upgrade:** Off (any version) → Device default. On with 1.2.0's Black or Wallpaper → Solid
  background. On with Weather sky, or no background saved (1.1.x, whatever its old "Use wallpaper
  background" switch said) → Animation.

- **When turned on:**
  - If the Shield setup script has been run, HomeDeck becomes the active screensaver straight away
    and remembers which screensaver was active before. Message: "HomeDeck screensaver is on."
  - If not, HomeDeck first shows a note "Pick HomeDeck Clock" / "Choose HomeDeck Clock in the
    list, then press Back." (OK closes it), then opens the Shield's own Screen saver settings. On
    return, the line under the row shows "In use as the TV's screensaver" or "Not selected in the
    Shield's screensaver settings".
  - If the setup script has not been run **and** the TV has no screensaver settings page that apps
    can open (Google TV, for example): HomeDeck Clock is taken back off the TV's screensaver list,
    the row stays on Device default, and the message "Couldn't open this TV's screensaver list. Run
    setup-shield.ps1 on the PC, then try again." shows.
- **When turned off:** the previous screensaver is put back (if HomeDeck changed it and is still
  the active one; a screensaver the user picked meanwhile is left alone). If there was no previous
  one, the Shield's own default comes back. HomeDeck Clock then disappears from the system list.
  Message: "HomeDeck screensaver is off."
  - If HomeDeck Clock is still the active screensaver and HomeDeck has no permission to change it
    (setup script not run), HomeDeck first shows a note "Pick another screensaver" / "HomeDeck Clock
    is still the TV's screensaver. Choose another one in the list, then press Back.", then opens the
    Shield's own Screen saver settings.
  - If the change is refused for another reason, the Screen saver settings open with the message
    "Pick another screensaver in the TV's settings." HomeDeck never claims the old screensaver is
    back when it is not.
  - If those settings cannot be opened on this TV, the same "Couldn't open this TV's screensaver
    list…" message shows instead. The switch is Off either way.
- `restore-shield.ps1` also removes HomeDeck's screensaver (other screensavers stay)
  ([home-button.md](home-button.md)).

## Not in version 1

| Left out | Notes |
|---|---|
| Removing built-in Amazon / Google apps ("debloat") | cleanyourtv does this over ADB; not wanted for v1 |
| Quick-settings row (Wi-Fi, input, sound) | Use the TV's own settings |
| Fire TV screensaver | Amazon's family-photo screensaver stays; see above |
| Content rows / "watch next" / recommendations | HomeDeck shows apps only |
| Voice search | The remote's voice button keeps its normal TV behaviour |
| Touch, mouse or phone control | Remote only |
| Layouts for portrait screens or phones | TV only |

- **1.2.2:** the screensaver sky is grown 1.2x from the top (the scene's land ends at y 900 because Home's tiles cover the rest), so it fills the whole screen with no black band; about 10% is cropped from each side.
