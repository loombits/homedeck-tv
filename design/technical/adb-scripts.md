# PC scripts

[Back to index](../technical.md) · User steps: [home-button.md](../functional/home-button.md)

- PowerShell scripts in `tools/` (Windows PowerShell 5.1 compatible), copied by `build.ps1` to
  `HomeDeck\output\tools\` (the user scripts and `HomeDeckAdb.psm1` only).
- `adb` is looked for next to the script, then in a `platform-tools\` subfolder next to it, then
  on the PATH. If missing, the script prints the download link
  <https://developer.android.com/tools/releases/platform-tools> and stops.
- Common steps in each setup / restore script:
  1. Ask for the TV's IP (or accept `-Ip`), validate it ([security.md](security.md#pc-scripts)).
  2. `adb connect <ip>:5555` (or the given port); if "unauthorized", tell the user to press Allow
     on the TV, wait for Enter, reconnect once.
  3. Probe: print model, Android / Fire OS version and build; stop if the device kind is wrong.
  4. Setup scripts: check HomeDeck is installed (`pm path com.loombits.homedeck`); stop with a clear
     message if not. Restore scripts work even if HomeDeck has been uninstalled.
  5. Do the work (below), printing each step in plain English.
  6. `adb disconnect`, then the reminder: "Turn ADB debugging off again on the TV: <menu path>."
     and "Then check it is closed: .\check-adb-closed.ps1 -Ip <ip>".
- Exit code 0 on success, 1 on any failure; nothing written to disk.

## `HomeDeckAdb.psm1` (shared module)

| Part | Functions |
|---|---|
| Pure helpers (mostly Pester-tested) | `ConvertTo-HomeDeckTarget` / `Test-HomeDeckIp` (IPv4, no leading zeros, default port 5555), `Get-HomeDeckDeviceKind` (`Amazon` or model `AFT*` → FireTV; `NVIDIA` or model `SHIELD*` → Shield; else Other), `Test-PackageName`, `Select-StockLaunchers`, `Split-ComponentList`, `Expand-ComponentName` (`pkg/.Cls` → `pkg/pkg.Cls`), `Test-ComponentListSafe`, `Test-/Add-/Remove-AccessibilityEntry` (either name form, others kept), `Split-ScreensaverSetting` (comma list → `Ours`, the other entries as `Rest`, and `RestSafe` when every other entry is a plain `pkg/class` name), `Invoke-RestoreStep` (runs one restore step; `$false` output or a thrown error → step failed, reported, script continues), `Get-ResolvedHome` (HomeDeck / Chooser / Other / None), `Test-PackageListed` |
| Console | `Write-Step`, `Write-Ok`, `Write-Note`, `Write-Problem`, `Write-AdbOffReminder` |
| adb access | `Read-HomeDeckTarget`, `Find-Adb`, `Invoke-Adb` (separate arguments, never throws), `Invoke-TvShell`, `Connect-/Disconnect-HomeDeckTv`, `Invoke-TvProbe`, `Test-TvPackageInstalled`, `Test-TvPackageDisabled`, `Assert-HomeDeckInstalled`, `Get-TvResolvedHome`, `Get-/Set-/Remove-TvSecureSetting` |

- `Set-TvSecureSetting` wraps the value in single quotes for the TV's shell and refuses any value
  containing a quote.

## `setup-shield.ps1 [-Ip] [-StockLauncher <pkg>|none]`

| Step | Command |
|---|---|
| Probe and install check | must be a Shield; HomeDeck installed |
| Turn off Google's TV home | for each of `com.google.android.tvlauncher` / `com.google.android.apps.tv.launcherx` that is present and not already off: `pm disable-user --user 0 <pkg>` |
| Check the Home button | `cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN`. HomeDeck **or the system chooser** (`…ResolverActivity`) = success, because the chooser still offers a Home path to HomeDeck. Anything else → `pm enable --user 0` the launchers just turned off, and stop |
| Allow one-step screensaver switching | `pm grant com.loombits.homedeck android.permission.WRITE_SECURE_SETTINGS` (a refusal is reported but does not undo the rest) |
| Tell the user | "Press Home on the remote. If asked, pick HomeDeck and choose Always." |

## `restore-shield.ps1 [-Ip] [-StockLauncher <pkg>]`

- Steps run in this order, each inside `Invoke-RestoreStep`: an error is printed and recorded, and
  the next step still runs. Any failed step makes the exit code 1.
- Google's home goes **first**, because it matters most: a later step that fails cannot leave the
  TV without a home screen.

| Step | Command |
|---|---|
| 1. Turn Google's TV home back on | `pm enable --user 0 <pkg>` for each known (or given) launcher that is present and off; if none is found, explain the by-hand route on the TV (step counts as failed) |
| 2. Take our screensaver out if it is active | `settings get secure screensaver_components`, split with `Split-ScreensaverSetting`. Not ours → left alone. Ours plus other entries that are all plain `pkg/class` names → `settings put` the others only. Ours alone (or others not safe to write back) → `settings delete secure screensaver_components` |
| 3. Remove the permission | if HomeDeck is installed: `pm revoke com.loombits.homedeck android.permission.WRITE_SECURE_SETTINGS` ("has not requested" counts as fine) |
| Tell the user | "Press Home on the remote and pick Google TV Home (Always)." |

## `setup-firetv.ps1 [-Ip]`

| Step | Command |
|---|---|
| Probe and install check | must be a Fire TV; HomeDeck installed |
| Read current list | `settings get secure enabled_accessibility_services` |
| Safety check | if any entry is not a plain `pkg/class` name (`Test-ComponentListSafe`), stop without changing anything, so other services are never damaged |
| Add ours (keep any others) | if missing, append `com.loombits.homedeck/com.loombits.homedeck.HomeCatcherService` with `:`, then `settings put secure enabled_accessibility_services '<list>'` |
| Switch accessibility on | `settings put secure accessibility_enabled '1'` unless already 1 |
| Check | read both back; success only if ours is listed and accessibility is 1 |
| Tell the user | "Press Home on the remote. HomeDeck should appear after a brief flash of Amazon's home." |

- **Re-run after every install (seen 2026-10-28):** on Fire OS an app update switched the Home
  catcher accessibility service off. After every `adb install -r` of a new HomeDeck build on the Fire
  TV, run `setup-firetv.ps1` again (it is safe to re-run; it only adds our entry if missing and turns
  accessibility back on).

## `restore-firetv.ps1 [-Ip]`

| Step | Command |
|---|---|
| Remove ours from the list | if listed (and the list is safe to write): drop our entry, `settings put` the rest; if nothing is left, `settings delete secure enabled_accessibility_services` and `settings put secure accessibility_enabled '0'` |
| Check | read back; success only if ours is gone |

## `check-adb-closed.ps1 [-Ip]`

- Opens a TCP connection to the TV's port 5555 (or the given port) for up to 3 seconds. Uses no
  adb and changes nothing.
- Open → "ADB is still open … turn off Network debugging" with both menu paths, exit 1.
  Closed → "ADB is closed" (plus a note that a switched-off TV also looks closed), exit 0.

## Notes

- The Fire TV scripts never overwrite other accessibility services the user has turned on.
- Re-running any script is safe (each step checks before changing).
- Pester tests (73, Pester 3.4 syntax) in `tools/tests/HomeDeckAdb.Tests.ps1` cover the pure
  helpers; the adb steps are tested by hand on the real devices.

## Safety rules taken from cleanyourtv's instructions (added 2026-10-22)

Source: <https://github.com/Gathin23/cleanyourtv> (README: "Protecting Home", "Restoring", `tv.py --probe`, `adb-closed.py`).

- **Probe first.** Every script starts by printing the model, Android / Fire OS version and build
  (`getprop ro.product.model`, `ro.build.version.release`, `ro.build.display.id`) and stops if the
  device type does not match the script (Shield script on a Fire TV or the reverse).
- **Only disable a stock home we recognise.** `setup-shield.ps1` disables the stock launcher only when it
  is one of `com.google.android.tvlauncher` or `com.google.android.apps.tv.launcherx`; `-StockLauncher <pkg>`
  overrides, `-StockLauncher none` leaves it alone.
- **Never leave the TV without a Home app.** After disabling, the script resolves the Home activity
  (`cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN`).
  If it lands on neither `com.loombits.homedeck` nor the system's "which home app?" chooser, it
  re-enables the stock launcher straight away (rollback) and stops with an explanation.
- **Restore is always possible.** The restore scripts re-enable both known stock launchers (whichever
  exist) and, as cleanyourtv notes, Settings → Apps on the TV can also re-enable them by hand.
- **Close ADB afterwards.** `check-adb-closed.ps1 -Ip <ip>` tests TCP port 5555 and says
  "ADB is closed" or "ADB is still open: turn off Network debugging". Every script ends by
  suggesting it.
- Debloat stays out of version 1 (agreed 2026-10-20), so cleanyourtv's `disable.sh` lists are not used.
