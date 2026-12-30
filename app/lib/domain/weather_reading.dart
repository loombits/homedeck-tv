import 'app_settings.dart';

/// The kind of sky, worked out from the WMO weather code Open-Meteo returns.
enum WeatherKind {
  clear,
  partly,
  overcast,
  fog,
  rain,
  snow,
  storm;

  /// WMO codes: 0 clear, 1–2 partly cloudy, 3 overcast, 45/48 fog, 51–67 and 80–82 rain (drizzle and
  /// showers included), 71–77 and 85–86 snow, 95–99 storm. Anything else counts as overcast.
  static WeatherKind fromCode(int code) => switch (code) {
    0 => clear,
    1 || 2 => partly,
    3 => overcast,
    45 || 48 => fog,
    >= 51 && <= 67 || >= 80 && <= 82 => rain,
    >= 71 && <= 77 || 85 || 86 => snow,
    >= 95 && <= 99 => storm,
    _ => overcast,
  };

  /// How much rain the sky draws for [code]: drizzle (51–57) half, heavy rain (65, 67, 82) 1.3x, else 1.
  static double rainAmount(int code) => switch (code) {
    >= 51 && <= 57 => 0.5,
    65 || 67 || 82 => 1.3,
    _ => 1,
  };
}

/// One current-weather result, as kept in `weather_cache.json`.
class WeatherReading {
  const WeatherReading({
    required this.temperature,
    required this.units,
    required this.weatherCode,
    required this.isDay,
    required this.fetchedAt,
    required this.lat,
    required this.lon,
    this.sunrise,
    this.sunset,
  });

  /// Still 1: [sunrise] and [sunset] are optional, so older caches load (without them) and older builds
  /// ignore them.
  static const schema = 1;

  final double temperature;
  final TempUnits units;
  final int weatherCode;
  final bool isDay;
  final DateTime fetchedAt;
  final double lat;
  final double lon;

  /// Today's sunrise and sunset at the place, as UTC instants (from the same request). Null when the
  /// answer had none, or in a cache written before 1.1.0.
  final DateTime? sunrise;
  final DateTime? sunset;

  WeatherKind get kind => WeatherKind.fromCode(weatherCode);

  /// "24°C": rounded to a whole number.
  String get temperatureText => '${temperature.round()}${units.symbol}';

  /// True when this reading was taken for the settings' city and units.
  bool matches(AppSettings settings) =>
      settings.weatherLat != null &&
      settings.weatherLon != null &&
      (settings.weatherLat! - lat).abs() < 0.001 &&
      (settings.weatherLon! - lon).abs() < 0.001 &&
      settings.units == units;

  Map<String, Object> toJson() => {
    'schema': schema,
    'fetchedAt': fetchedAt.toIso8601String(),
    'temperature': temperature,
    'units': units.name,
    'weatherCode': weatherCode,
    'isDay': isDay,
    'lat': lat,
    'lon': lon,
    if (sunrise != null) 'sunrise': sunrise!.toIso8601String(),
    if (sunset != null) 'sunset': sunset!.toIso8601String(),
  };

  static WeatherReading? fromJson(Map<String, Object?> json) {
    final version = json['schema'];
    final fetchedAt = json['fetchedAt'] is String ? DateTime.tryParse(json['fetchedAt'] as String) : null;
    final temperature = json['temperature'];
    final code = json['weatherCode'];
    final lat = json['lat'];
    final lon = json['lon'];
    if (version is! int || version > schema || fetchedAt == null) return null;
    if (temperature is! num || code is! num || lat is! num || lon is! num) return null;
    return WeatherReading(
      temperature: temperature.toDouble(),
      units: TempUnits.fromJson(json['units']),
      weatherCode: code.toInt(),
      isDay: json['isDay'] != false,
      fetchedAt: fetchedAt,
      lat: lat.toDouble(),
      lon: lon.toDouble(),
      sunrise: _utc(json['sunrise']),
      sunset: _utc(json['sunset']),
    );
  }

  static DateTime? _utc(Object? value) => value is String ? DateTime.tryParse(value)?.toUtc() : null;
}
