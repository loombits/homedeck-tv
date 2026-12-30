package com.loombits.homedeck

import android.content.Context
import org.json.JSONObject
import java.io.File
import kotlin.math.abs
import kotlin.math.roundToInt

/** What the screensaver shows, read once when it starts. */
data class DreamData(
    /** Animation (Flutter sky, under the clock) or solid. Solid when the files cannot be read. */
    val background: DreamBackground = DreamBackground.SOLID,
    val showDate: Boolean = true,
    val weather: DreamWeather? = null,
)

data class DreamWeather(val text: String, val kind: WeatherKind, val isDay: Boolean)

/**
 * Reads the files the Flutter side writes into the app's private folder (`settings.json`,
 * `weather_cache.json`). Any problem gives the plain dark clock with no weather.
 * The screensaver never fetches weather itself; it shows the last saved reading for the current city.
 */
object SharedFiles {
    fun load(context: Context): DreamData = try {
        val dir = context.filesDir
        val settings = readJson(File(dir, "settings.json")) ?: return DreamData()
        DreamData(
            background = DreamBackground.of(settings.opt("screensaverBackground") as? String),
            showDate = settings.optBoolean("showDate", true),
            weather = weather(settings, readJson(File(dir, "weather_cache.json"))),
        )
    } catch (e: Exception) {
        DreamData()
    }

    private fun weather(settings: JSONObject, cache: JSONObject?): DreamWeather? {
        if (cache == null || !settings.optBoolean("weatherOn", false)) return null
        val lat = settings.optDouble("weatherLat", Double.NaN)
        val lon = settings.optDouble("weatherLon", Double.NaN)
        val units = settings.optString("units", "c")
        val sameCity = abs(cache.optDouble("lat", Double.NaN) - lat) < 0.001 && abs(cache.optDouble("lon", Double.NaN) - lon) < 0.001
        if (!sameCity || cache.optString("units", "c") != units || !cache.has("temperature")) return null
        val symbol = if (units == "f") "°F" else "°C"
        return DreamWeather(
            text = "${cache.getDouble("temperature").roundToInt()}$symbol",
            kind = WeatherKind.fromCode(cache.optInt("weatherCode", 3)),
            isDay = cache.optBoolean("isDay", true),
        )
    }

    private fun readJson(file: File): JSONObject? =
        if (file.isFile && file.length() < MAX_JSON) JSONObject(file.readText()) else null

    private const val MAX_JSON = 64 * 1024
}
