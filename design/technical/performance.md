# Performance

[Back to index](../technical.md)

## Targets

| Measure | Target |
|---|---|
| Home screen visible after Home press (warm, process alive) | under 1.5 s (normally instant: activity brought to front) |
| Cold start to clock + wallpaper | under 2.5 s on Fire TV Stick 4K |
| Highlight move (arrow press to animation start) | one frame (16 ms) |
| Memory while idle on home | aim under 150 MB |

## How

- **Banners decoded once:** `AppsRepository` keeps decoded banners in an LRU cache of about 60
  entries; icons in a second LRU. Entries for a package are dropped only on its `replaced` or
  `removed` event.
- **Lazy images:** a tile asks for its banner/icon only when built; off-screen grid rows are not
  built (`GridView.builder`). Banners are sized to the tile with `cacheWidth` so Flutter does not
  keep full-size bitmaps.
- **Kotlin side:** bitmap rendering runs on a background executor, never on the main thread.
- **App list:** re-read only at start and on package events, never on a timer or on resume.
- **Weather:** at most one request per 30 minutes, only while the home screen is visible.
- **Clock:** one timer aligned to the minute boundary, not a per-second timer.
- **Weather sky (1.1.0):** see [Weather sky](#weather-sky-110) below.
- **Screensaver:** native Kotlin clock view; one redraw per minute plus a 2 s drift animation. Solid
  background runs no Flutter engine. Animation (weather sky) (Shield only, 1.2.0) runs a second engine
  with the full-tier sky at 30 fps (same slow-frame step-down as Home) for as long as the screensaver
  shows; Home's own sky frees its images meanwhile (HomeDeck is in the background), and the engine is
  destroyed on wake.
- **No keep-screen-on, no wake locks, no background services** except the system-bound
  accessibility service (idle until Amazon's home appears) and the screensaver when the system starts it.

## Weather sky (1.1.0)

- **Bake once, blit per frame.** `SkyBaker` pre-renders everything per scene change (`PictureRecorder`
  then `toImageSync`): sky, 3 hill strips, cloud bank, sea strip, cloud / fog / sun / moon sprites.
  Per frame the painter only does `drawImage` / `drawImageRect` (visible part of each strip), batched
  `drawRawPoints` for rain, snow and stars, and one `drawRawAtlas` for all birds. Paper grain, blur and
  blotches exist only in the baked images.
- **Frames only per step (1.2.1):** a periodic `Timer` (1/30 s, light tier 1/15 s) moves the time
  and so repaints the sky; nothing else asks for frames while Home is idle, so the TV draws 30 (15)
  frames a second instead of 60. The 1.1.0-1.2.0 vsync `Ticker` asked for a frame every vsync even
  when the time did not move (Shield logged `drawn=59.9/s` at fps=30; the in-between frames
  re-composited unchanged layers). The timer stops under another screen (`TickerMode`), in the
  background, with the grid open and in Reduced. Focus animations keep 60.
- **Isolation:** the sky painter sits in its own `RepaintBoundary`, the shade in a second one that
  never repaints; the shelf, clock and tiles keep theirs.
- **Overdraw** (full screens of pixels per frame, from the mock-up's measurements, before the shade):
  clear day 1.8x, partly 1.9x, overcast 2.9x, rain 3.3x, storm 3.3x, snow 2.3x, fog 3.0x, night
  1.7-1.8x, sunrise/sunset 1.9x. The near hills now stop at 900 px (the shade is solid there) and the
  shade is drawn only where it is not see-through (about 0.7x), so a storm frame is about 3.8x on the
  full tier; the light tier (below) brings rain and storm back to about 3.3x. To be measured on the
  Fire TV with `flutter run --profile` before tuning further.
- **Step-down chain:** Fire TV starts on the light tier (no farthest cloud layer when there is more
  than one, half the rain, snow and stars). When 20 of 60 frames take longer than the tier's limit to
  rasterise (`addTimingsCallback`; full 12 ms, light 40 ms since 1.2.1: the Fire TV 4K Max draws a
  light frame in ~23 ms, max 65, which the old 16 ms limit counted as slow 83 of 85 times), the sky
  steps down: full → light (rebaked) → still frame. Frames during a bake and the first 2 s after an
  install, a return to Home or an uncover are not counted, and a return or uncover clears the step
  down (the Shield's Home stayed frozen after waking from the screensaver). Low-RAM detection
  (`ActivityManager.isLowRamDevice`) would need a new channel call and is not done.
- **Stopped when not seen:** the step timer stops while a route covers Home and while HomeDeck is
  hidden or paused, and is stopped while the grid is open (the sky is under the grid's 60%
  overlay) and in Reduced motion (one still frame, repainted only when the scene changes; the clock
  checks the scene once a minute).
- **Bake scheduling:** a scene change bakes 1 s after it is wanted (clears the Home entrance), one
  piece per frame (sky; each hill strip; bank and sea; clouds; the rest), each a `PictureRecorder`
  recording turned into an image with `toImageSync` (pixels are produced on the raster thread, not the
  UI thread). The old scene stays on screen until the new one is complete. Nothing is baked while Home
  is covered or in the background (the change waits until Home shows), nor while the TV type is still
  unknown (plain sky gradient), so the Shield bakes once. Day scenes no longer depend on the moon, so
  they are not rebaked daily; a weather change keeps the landscape's shape (fixed landscape seeds).
- **Memory:** about 25 MB of images per scene (strips ~8 MB, sky ~4 MB, bank ~2 MB, clouds up to
  ~10 MB when overcast). On a scene change the old scene is freed right after the 1920×1080 snapshot
  (~8 MB) is taken; the snapshot lives for the 2 s cross-fade. When HomeDeck goes to the background
  (another app, screensaver) the scene's images are freed and rebaked on return. The bird sheet
  (420×1680, about 2.8 MB) and the noise tile (256×256) are made once.
- **Bake cost:** not measured on a device yet; spread over about 7 frames.

## Accepted cost

- Flutter adds about 10–15 MB to the APK and a slightly slower cold start than a native app
  ([stack.md](stack.md)). As a home screen, HomeDeck usually stays in memory.
