package com.loombits.homedeck

/**
 * Settings → Screensaver (Animation / Solid background), stored in `settings.json` as
 * `screensaverBackground` ("sky" / "solid"; Dart `ScreensaverBackground`). SKY runs the Flutter sky
 * under the clock; SOLID is the plain dark clock screen, drawn natively with no Flutter engine.
 * "Device default" is not a background: HomeDeck is then not the TV's screensaver at all.
 */
enum class DreamBackground {
    SKY, SOLID;

    companion object {
        /**
         * [stored] is the `screensaverBackground` value. 1.2.0's "black" reads as SOLID and "wallpaper" as SKY
         * (Wallpaper was dropped in 1.2.1); missing or unknown reads as SKY. Same rule as the Dart side.
         */
        fun of(stored: String?): DreamBackground = when (stored) {
            "solid", "black" -> SOLID
            else -> SKY
        }
    }
}
