package com.loombits.homedeck

/**
 * The kind of sky from a WMO weather code. Matches the Dart `WeatherKind` except that the screensaver has
 * no partly-cloudy glyph: Dart's partly (1, 2) and overcast (3) are both CLOUDY here.
 */
enum class WeatherKind {
    CLEAR, CLOUDY, FOG, RAIN, SNOW, STORM;

    companion object {
        fun fromCode(code: Int): WeatherKind = when (code) {
            0 -> CLEAR
            1, 2, 3 -> CLOUDY
            45, 48 -> FOG
            in 51..67, in 80..82 -> RAIN
            in 71..77, 85, 86 -> SNOW
            in 95..99 -> STORM
            else -> CLOUDY
        }
    }
}
