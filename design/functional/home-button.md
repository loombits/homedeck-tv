# Home button

[Back to index](../functional.md) · Reached from [Settings](settings.md) → Home button, and step 3 of [First run](first-run.md)

The Home button works differently on the two TVs.

## Summary

| | NVIDIA Shield | Fire TV Stick 4K |
|---|---|---|
| Can HomeDeck be the real home screen? | **Yes** | **No** — Fire OS does not allow it ([AFTVnews](https://www.aftvnews.com/?p=44313)) |
| How Home reaches HomeDeck | Home opens HomeDeck directly | "Home catcher" opens HomeDeck on top of Amazon's home (best effort) |
| One-time setup from a PC | `setup-shield.ps1` | `setup-firetv.ps1` |
| Undo script | `restore-shield.ps1` | `restore-firetv.ps1` |
| Status in Settings | "HomeDeck is your home screen" / "Not your home screen yet" | "Home catcher is on" / "off" / "not set up" |

## NVIDIA Shield

- HomeDeck is a real home screen app. Android TV's own launcher normally takes the Home button, so
  it is turned off once from a PC.
- **`setup-shield.ps1`** (run on the PC):
  1. Asks for the Shield's IP address (or takes `-Ip`) and connects to it.
  2. Prints the model, Android version and build, and stops without changing anything if the TV
     is not a Shield (for example a Fire TV).
  3. Checks HomeDeck is installed; stops with "Install the HomeDeck APK first" if not.
  4. Turns off Google's TV home screen for this user (whichever of the two known Google home apps
     is present). It is not deleted and can be turned back on.
  5. Checks what the Home button opens now. HomeDeck, or the "which home app?" chooser with
     HomeDeck in it, both count as success. If anything else would open, it turns Google's home
     straight back on, so the TV is never left without a home screen, and stops.
  6. Gives HomeDeck permission to switch the screensaver, so the optional
     [HomeDeck screensaver](screensaver-and-scope.md#shield-homedeck-clock-screensaver-optional)
     can be turned on and off from Settings in one step. If the TV refuses, everything else still
     works.
  7. Tells the user: "Press Home on the remote. If asked, pick HomeDeck and choose Always."
  8. Reminds the user to turn debugging off and to run `check-adb-closed.ps1`.
- **`restore-shield.ps1`**: first turns Google's TV home screen back on (the most important step),
  then removes HomeDeck's screensaver if it was active (other screensavers in the list stay), then
  removes the screensaver permission. If one step fails it says so and still runs the others.
  Works even after HomeDeck is uninstalled. Then press Home and pick Google TV Home (Always). Without a PC, Google's home can
  also be turned back on by hand: Settings → Apps → show system apps → Android TV Home → Enable.
- **Trade-off:** with Google's home screen off, its recommendations rows are not available.
  Running the restore script brings them back.
- **Settings → Home button** shows whether HomeDeck is the default home right now, checked each
  time the page opens.

## Fire TV — "Home catcher"

- **What it does:** when Amazon's home screen appears (after Home is pressed, or after waking),
  HomeDeck opens on top of it straight away, with the highlight back on the dock (same as pressing
  Home on the Shield). Two Amazon-home appearances within 1.5 seconds open HomeDeck only once.
- **Only Amazon's home screen itself counts.** Amazon's voice search results, detail pages,
  notifications and app library do not pull HomeDeck in front. (Which Amazon windows are "the home
  screen" is still to be confirmed on a real Fire TV Stick.)
- **What to expect (best effort):**
  - Amazon's home flashes on screen briefly before HomeDeck appears.
  - A Fire OS update can switch it off or stop it working. If so, run `setup-firetv.ps1` again.
  - It may need turning on again after some restarts ([AFTVnews](https://www.aftvnews.com/?p=42631)).
- **How it is turned on:** `setup-firetv.ps1` from the PC switches on HomeDeck's helper in the
  TV's accessibility settings. This cannot be done from the TV's own menus reliably, so the PC
  script is the supported way.
- **How it appears in the TV's accessibility settings:** "HomeDeck Home catcher", with the
  description "Opens HomeDeck when Amazon's home screen appears. It only learns that Amazon's home
  screen has opened: it cannot read the screen, see remote button presses or send anything anywhere."
- **What the helper can see:** only the fact that Amazon's home screen has appeared. It cannot
  read the screen, see key presses, or send anything anywhere.
- **`setup-firetv.ps1`** also checks the TV is a Fire TV and HomeDeck is installed, keeps every
  other accessibility service that is already on, and refuses to change anything if the TV's
  accessibility list holds an entry it cannot safely write back.
- **On/off switch in Settings → Home button** ("Home catcher", "Opens HomeDeck when Amazon's home
  screen appears"): turns catching on or off without the PC. If the helper has not been set up,
  the switch is greyed out with "Run setup-firetv.ps1 from a PC first".
- **`restore-firetv.ps1`**: removes the helper from the TV's accessibility settings and keeps any
  other services. If none are left, accessibility is switched off. Works even after HomeDeck is
  uninstalled.

### Amazon home escape

- Some things live only in Amazon's home (Prime Video profile settings, Amazon Photos screensaver
  set-up, Fire TV notifications).
- **Settings → Amazon home** (Fire TV only) opens Amazon's home screen and pauses the catcher for
  **2 minutes**, so the user can get around Amazon's menus. After 2 minutes, the next Home press
  returns to HomeDeck as normal. If the TV's clock is wrong after a restart, the pause can never
  last longer than 2 minutes.

### Fallback: remap a remote button

- If the catcher stops working, a button-remapping app can make one of the remote's buttons open
  HomeDeck. This is the most durable option reported in 2026
  ([AFTVnews](https://www.aftvnews.com/?p=44313)).
- Settings → Home button explains this in one paragraph; HomeDeck does not install or set up any
  remapping app itself.

## Before running any script: what the PC and TV need

- **On the PC:** Android "platform-tools" (contains `adb`), from
  <https://developer.android.com/tools/releases/platform-tools>. The scripts look for `adb` next to
  the script, in a `platform-tools` folder next to the script, or on the PATH, and say how to get
  it if it is missing.
- **On the TV:** ADB debugging turned on, as below. The PC and TV must be on the same home network.
- The scripts are in `HomeDeck\output\tools\` (keep `HomeDeckAdb.psm1` in the same folder; all
  scripts use it).
- **First connection:** the TV shows "Allow debugging?". Choose Allow (tick "Always allow from this
  computer" if you will run the scripts again).

### Turning on ADB debugging — NVIDIA Shield

1. Settings → Device Preferences → About.
2. Highlight **Build** and press OK 7 times, until "You are now a developer" appears.
3. Back to Device Preferences → **Developer options**.
4. Turn on **Network debugging**. The IP address to type into the script is shown there.

### Turning on ADB debugging — Fire TV

1. Settings → My Fire TV → About.
2. Highlight the device name (e.g. "Fire TV Stick 4K") and press OK 7 times, until it says you are
   a developer.
3. Back to My Fire TV → **Developer Options**.
4. Turn on **ADB debugging**.
5. IP address: Settings → My Fire TV → About → **Network**.

### Afterwards

- **Turn ADB debugging off again** (same menu). Every script ends with this reminder. Leaving it on
  lets any device on the home network that the user approves control the TV.
- **Check it is closed:** `.\check-adb-closed.ps1 -Ip <TV IP>` (with the TV switched on) says
  "ADB is closed" or "ADB is still open … turn off Network debugging". It uses no adb and changes nothing.
- The setup stays in place after ADB debugging is turned off.

## Install on the Shield

One-time steps to get HomeDeck onto the Shield and make it the home screen.

1. **Developer options:** on the Shield, Settings → Device Preferences → About. Highlight
   **Build** and press OK 7 times until "You are now a developer" appears.
2. **Network debugging:** Device Preferences → Developer options → turn on **Network debugging**.
   Note the IP address shown there.
3. **Install the APK** (`HomeDeck\output\HomeDeck-x.y.z.apk`), either way:
   - From the PC: `adb connect <ip>`, then `adb install HomeDeck-x.y.z.apk` (choose Allow on the
     TV the first time).
   - Or with a sideload app on the TV, such as Downloader or Send Files to TV.
4. **Run the setup script** on the PC, in `HomeDeck\output\tools`:
   `.\setup-shield.ps1 -Ip <ip>`.
5. **Press Home** on the remote. If asked, pick **HomeDeck** and choose **Always**.
6. **Close debugging again:** turn Network debugging off on the Shield, then on the PC run
   `.\check-adb-closed.ps1 -Ip <ip>` and confirm it says "ADB is closed".

- Later updates: install the new APK over the old one the same way (step 3). The setup does not
  need to be run again.

## Settings → Home button page layout

- Top: status line for this TV (see Summary table), with a green or amber dot.
- Fire TV only: the Home catcher switch.
- Middle: "One-time setup from a PC:" and the numbered steps for this TV (Shield: 5 steps ending
  with "Press Home… choose Always" and "turn Network debugging off again"; Fire TV: 4 steps).
- Fire TV only: the fallback paragraph (run `setup-firetv.ps1` again after an update, or use a
  button-remapping app).
- Bottom: "Check again" row that refreshes the status. The status is also re-checked when
  HomeDeck comes back to the front.

## Sources

- Fire TV launcher restrictions and workarounds: <https://www.aftvnews.com/?p=44313>,
  <https://www.aftvnews.com/amazon-blocks-custom-home-launchers-with-latest-fire-tv-software-update/>
- Accessibility-based "catch Amazon home" approach: <https://www.aftvnews.com/?p=42631>,
  <https://forum.xda-developers.com/t/app-firetv-noroot-launcher-manager-change-launcher-without-root.4176349/post-88339353>
- Disabling the Shield launcher: <https://gitlab.com/etienn01/flauncher/-/issues/42>,
  <https://droidwin.com/?p=7893>
- Android developer options: <https://developer.android.com/studio/debug/dev-options>
- Installing an APK with adb (`adb install`): <https://developer.android.com/tools/adb#move>
- Fire TV ADB debugging: <https://developer.amazon.com/docs/fire-tv/connecting-adb-to-device.html>
