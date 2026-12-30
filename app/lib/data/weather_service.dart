import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../domain/app_settings.dart';
import '../domain/weather_reading.dart';
import 'json_file_store.dart';

/// Fetches a URL and returns its body. Throws on any failure (no network, timeout, non-200, too big).
typedef HttpGet = Future<String> Function(Uri uri);

/// City search could not reach Open-Meteo (as opposed to "no matches").
class WeatherNetworkException implements Exception {
  const WeatherNetworkException(this.cause);

  final Object cause;

  @override
  String toString() => 'WeatherNetworkException($cause)';
}

/// Open-Meteo city search and current weather, over HTTPS only, plus `weather_cache.json`.
/// Only the typed city name, or the place's position and the units, are ever sent.
class WeatherService {
  WeatherService(this._cache, {HttpGet? get, DateTime Function()? now})
    : _get = get ?? httpsGet,
      _now = now ?? DateTime.now;

  static const timeout = Duration(seconds: 10);
  static const maxBody = 256 * 1024;
  static const maxPlaces = 5;

  final JsonFileStore _cache;
  final HttpGet _get;
  final DateTime Function() _now;

  /// Up to 5 places for [name]. Empty list = no matches. Throws [WeatherNetworkException] when the
  /// search could not be done (no internet, timeout, bad answer).
  Future<List<GeoPlace>> searchCity(String name) async {
    final query = name.trim();
    if (query.isEmpty) return const [];
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': query,
      'count': '$maxPlaces',
      'language': 'en',
      'format': 'json',
    });
    try {
      return parsePlaces(await _get(uri).timeout(timeout));
    } on Object catch (e) {
      throw WeatherNetworkException(e);
    }
  }

  /// Fetches the current weather and saves it to the cache. Null on any failure; the cache is kept.
  Future<WeatherReading?> fetch({required double lat, required double lon, required TempUnits units}) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': lat.toStringAsFixed(4),
      'longitude': lon.toStringAsFixed(4),
      'current': 'temperature_2m,weather_code,is_day',
      'daily': 'sunrise,sunset',
      'forecast_days': '1',
      'temperature_unit': units == TempUnits.f ? 'fahrenheit' : 'celsius',
      'timezone': 'auto',
    });
    final WeatherReading reading;
    try {
      reading = parseCurrent(await _get(uri).timeout(timeout), lat: lat, lon: lon, units: units, fetchedAt: _now());
    } on Object catch (e) {
      debugPrint('WeatherService: fetch failed: $e');
      return null;
    }
    try {
      await _cache.write(reading.toJson());
    } on Object catch (e) {
      debugPrint('WeatherService: could not save the cache: $e');
    }
    return reading;
  }

  /// The last saved reading, whatever its city; the caller checks [WeatherReading.matches].
  Future<WeatherReading?> loadCache() async {
    final json = await _cache.read();
    return json == null ? null : WeatherReading.fromJson(json);
  }

  /// Geocoding answer → places. A missing `results` key means no matches. Throws [FormatException] on
  /// anything that is not the expected JSON.
  static List<GeoPlace> parsePlaces(String body) {
    final json = jsonDecode(body);
    if (json is! Map) throw const FormatException('not an object');
    final results = json['results'];
    if (results == null) return const [];
    if (results is! List) throw const FormatException('results is not a list');
    final places = <GeoPlace>[];
    for (final item in results) {
      if (item is! Map) continue;
      final name = item['name'];
      final lat = item['latitude'];
      final lon = item['longitude'];
      if (name is! String || lat is! num || lon is! num) continue;
      final parts = <String>[name];
      for (final key in ['admin1', 'country']) {
        final part = item[key];
        if (part is String && part.isNotEmpty && !parts.contains(part)) parts.add(part);
      }
      places.add(GeoPlace(name: parts.join(', '), lat: lat.toDouble(), lon: lon.toDouble()));
      if (places.length == maxPlaces) break;
    }
    return places;
  }

  /// Forecast answer → reading. Throws [FormatException] when `current` is missing or wrong. Today's
  /// sunrise and sunset are optional: missing or broken ones are left out, never an error.
  static WeatherReading parseCurrent(
    String body, {
    required double lat,
    required double lon,
    required TempUnits units,
    required DateTime fetchedAt,
  }) {
    final json = jsonDecode(body);
    final current = json is Map ? json['current'] : null;
    if (current is! Map) throw const FormatException('no current weather');
    final temperature = current['temperature_2m'];
    final code = current['weather_code'];
    if (temperature is! num || code is! num) throw const FormatException('missing temperature or code');
    return WeatherReading(
      temperature: temperature.toDouble(),
      units: units,
      weatherCode: code.toInt(),
      isDay: current['is_day'] != 0,
      fetchedAt: fetchedAt,
      lat: lat,
      lon: lon,
      sunrise: _sunEvent(json as Map, 'sunrise'),
      sunset: _sunEvent(json, 'sunset'),
    );
  }

  /// `daily.<key>[0]` is the place's local wall-clock time ("2026-10-27T07:21", `timezone=auto`);
  /// `utc_offset_seconds` turns it into a UTC instant so it can be compared with this TV's clock.
  static DateTime? _sunEvent(Map<dynamic, dynamic> json, String key) {
    final daily = json['daily'];
    final offset = json['utc_offset_seconds'];
    if (daily is! Map || offset is! num) return null;
    final times = daily[key];
    if (times is! List || times.isEmpty || times.first is! String) return null;
    final local = DateTime.tryParse('${times.first}Z');
    return local?.subtract(Duration(seconds: offset.toInt()));
  }

  /// The real [HttpGet]: HTTPS only, no redirects, [limit] (10 s) for the whole request, body capped at
  /// 256 KB, status 200 only. The client is force-closed on every exit, so a timed-out request does not
  /// keep its socket open.
  static Future<String> httpsGet(Uri uri, {Duration limit = timeout}) async {
    if (uri.scheme != 'https') throw ArgumentError('HTTPS only');
    final client = HttpClient()..connectionTimeout = limit;
    try {
      return await _read(client, uri).timeout(limit);
    } finally {
      client.close(force: true);
    }
  }

  static Future<String> _read(HttpClient client, Uri uri) async {
    final request = await client.getUrl(uri);
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) throw HttpException('status ${response.statusCode}', uri: uri);
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      bytes.add(chunk);
      if (bytes.length > maxBody) throw const HttpException('answer too big');
    }
    return utf8.decode(bytes.takeBytes());
  }
}
