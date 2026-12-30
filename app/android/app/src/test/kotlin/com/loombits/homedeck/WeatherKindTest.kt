package com.loombits.homedeck

import org.junit.Assert.assertEquals
import org.junit.Test

class WeatherKindTest {
    @Test
    fun mapsWmoCodesLikeTheDartSide() {
        assertEquals(WeatherKind.CLEAR, WeatherKind.fromCode(0))
        assertEquals(WeatherKind.CLOUDY, WeatherKind.fromCode(1))
        assertEquals(WeatherKind.CLOUDY, WeatherKind.fromCode(2))
        assertEquals(WeatherKind.CLOUDY, WeatherKind.fromCode(3))
        assertEquals(WeatherKind.FOG, WeatherKind.fromCode(45))
        assertEquals(WeatherKind.RAIN, WeatherKind.fromCode(61))
        assertEquals(WeatherKind.RAIN, WeatherKind.fromCode(81))
        assertEquals(WeatherKind.SNOW, WeatherKind.fromCode(73))
        assertEquals(WeatherKind.SNOW, WeatherKind.fromCode(86))
        assertEquals(WeatherKind.STORM, WeatherKind.fromCode(95))
        assertEquals(WeatherKind.CLOUDY, WeatherKind.fromCode(1000))
    }
}
