# Security

## Reporting a problem

Please report security problems privately: on GitHub, open the **Security** tab and choose **Report a vulnerability**.
Don't open a public issue for them. Only the newest version gets fixes.

## What HomeDeck can and can't do

- **Network:** HTTPS only, to Open-Meteo, and only if you set a city. It sends the city you type, then its position and
  your temperature unit. There are no accounts, ads or analytics.
- **Fire TV helper:** an accessibility service that only learns when Amazon's home screen opens. It can't read the screen
  or see button presses.
- **Shield permission:** `WRITE_SECURE_SETTINGS`, used only to choose the screensaver. The setup script grants it and the
  restore script takes it away.
- **Pictures:** read only if you choose one as your wallpaper.

**ADB debugging:** the setup scripts need it on for a few minutes. Turn it off afterwards, because anyone your TV trusts
over ADB can control it. `tools/check-adb-closed.ps1` checks that it's closed.

More detail: [design/technical/security.md](design/technical/security.md).
