# Weather

[Back to index](../functional.md) · Reached from [Settings](settings.md) → Weather

## Where the weather comes from

- **Open-Meteo**: free, no key, no account, no sign-up.
- City search sends only the typed city name. The weather request sends only the city's position
  and the chosen units. Nothing about the user or the TV.
- Credit "Weather data by Open-Meteo.com" is shown in the Weather pane and in [About](settings.md#about).

## Settings

| Option | What it does |
|---|---|
| **Show weather** | On/off switch. Turns on by itself when a city is picked. Greyed out with "Choose a city first" until a city is set |
| **City** | Opens the city search (below). The chosen place, e.g. "Pune, Maharashtra, India", is shown under the option ("Not set" before) |
| **Units** | °C or °F; OK switches. Default °C |

## City search

- **Why HomeDeck has its own keyboard:** the TV keyboards differ between the Shield and Fire TV
  and are awkward with a remote; one big-key layout works the same on both.
- **Screen:** title "Type your city", the hint "Use the arrows and OK, then choose Search.", a
  text box (shows "City name" when empty), the keyboard on the left, results on the right.
- **Keyboard:** three rows of big keys A–Z plus `-` `'` `.` `,`, then a bottom row with
  **Space**, **Delete** and **Search**. Arrows move between keys; OK types the key. The first
  letter of each word is a capital, the rest lower case. Up to 60 characters.
- **Search** asks Open-Meteo and lists up to 5 places; the highlight moves to the first one.
- **Moving to the results:** Right from the last key of a row jumps to the results; Left from a
  result goes back to the keyboard. Up / Down move through the results; OK picks one and closes
  the search.
- **Back:** from a result returns to the keyboard; from the keyboard closes the search with nothing changed.
- A real keyboard (or a remote with letter keys) also works: letters, space, the marks above, and
  Backspace.
- Messages in the results area:
  - While searching: "Searching…"
  - No matches: "No place found with that name. Check the spelling and try again."
  - No internet: "Can't search right now. Check the TV's internet connection."

## What shows on the home screen

- Small weather icon (sun, partly cloudy, cloud, rain, snow, storm, fog; moon versions at night for
  clear and partly cloudy) and the current temperature rounded to a whole number, e.g. "24°C".
- The [weather sky](home-screen.md#weather-sky-110) behind the whole home screen (1.1.0).

## Weather sky

The same request also asks for today's sunrise and sunset (`daily=sunrise,sunset`); no extra call,
key or permission. The moon's phase is worked out from the date.

| Open-Meteo weather code | Sky |
|---|---|
| 0 | Clear |
| 1, 2 | Partly cloudy (1.0 showed 1 as clear and 2 as cloudy) |
| 3 | Overcast |
| 45, 48 | Fog |
| 51-57 (drizzle) | Rain, half the drops |
| 61-67, 80-82 | Rain; 65, 67 and 82 (heavy) 30% more drops |
| 71-77, 85, 86 | Snow |
| 95-99 | Thunderstorm |
| anything else | Overcast |

| Time of day | Rule |
|---|---|
| Sunrise | within 45 minutes of today's sunrise |
| Sunset | within 45 minutes of today's sunset |
| Day / night | between sunrise and sunset / otherwise. Without sun times (or with ones more than 7 days old): the reading's day/night flag if it is under an hour old, otherwise 7 AM-7 PM local time |

- A reading over 3 hours old (offline) no longer sets the weather: the sky goes clear, while the
  corner keeps showing the old reading with its "updated" time.
- Weather turned off or no city: the clear sky for the time of day.

## Refresh

- Fetched when the home screen appears, if the last result is older than 30 minutes (or the last
  fetch failed).
- While the home screen stays visible, fetched again every 30 minutes. A reading at least 29
  minutes old counts as due (1-minute tolerance), so a timer tick never skips a turn because the
  last reading is a few seconds short of 30 minutes.
- Fetched straight away when the city or units change.
- Not fetched while another app is open. Nothing runs in the background.
- The last result is kept on the TV, so the weather shows at once after a restart.

## Offline and error behaviour

| Situation | What the user sees |
|---|---|
| Fetch works | Icon and temperature; no time line |
| Fetch fails, an earlier result exists | The earlier result, with a small "updated 3:30 PM" line under it |
| Result is more than an hour old (for example the home screen was not shown for a while) | The same "updated 3:30 PM" line until a fresh result arrives |
| Earlier result is from a previous day | "updated Mon 9:15 PM" |
| Fetch fails, nothing was ever fetched | Weather spot stays empty. No error text |
| Weather turned off, or no city set | Weather spot stays empty |

## Sources

- Open-Meteo forecast API: <https://open-meteo.com/en/docs>
- Open-Meteo geocoding API (city search): <https://open-meteo.com/en/docs/geocoding-api>
