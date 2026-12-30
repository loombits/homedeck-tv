import 'package:flutter/material.dart';

import '../../domain/weather_reading.dart';

/// Maps the weather kind and day/night to a bundled Material icon (sun, cloud, rain, snow, storm, fog;
/// moon versions at night for clear and partly cloudy skies).
abstract final class WeatherIcons {
  static IconData of(WeatherKind kind, {required bool isDay}) => switch (kind) {
    WeatherKind.clear => isDay ? Icons.wb_sunny_outlined : Icons.nightlight_outlined,
    WeatherKind.partly => isDay ? Icons.wb_cloudy_outlined : Icons.nights_stay_outlined,
    WeatherKind.overcast => Icons.cloud_outlined,
    WeatherKind.fog => Icons.foggy,
    WeatherKind.rain => Icons.umbrella_outlined,
    WeatherKind.snow => Icons.ac_unit,
    WeatherKind.storm => Icons.thunderstorm_outlined,
  };
}
