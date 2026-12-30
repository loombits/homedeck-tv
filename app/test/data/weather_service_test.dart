import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/data/json_file_store.dart';
import 'package:homedeck/data/settings_providers.dart';
import 'package:homedeck/data/weather_service.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/weather_reading.dart';

import '../helpers/fakes.dart';

String place(String name, {String? admin, String? country, double lat = 1, double lon = 2}) =>
    jsonEncode({'name': name, 'latitude': lat, 'longitude': lon, 'admin1': ?admin, 'country': ?country});

const current = '{"current":{"time":"2026-10-20T15:30","temperature_2m":24.3,"weather_code":2,"is_day":1}}';

void main() {
  group('parsing', () {
    test('geocoding: no results, one, and at most five', () {
      expect(WeatherService.parsePlaces('{"generationtime_ms":0.5}'), isEmpty);
      final one = WeatherService.parsePlaces(
        '{"results":[${place('Pune', admin: 'Maharashtra', country: 'India', lat: 18.52, lon: 73.86)}]}',
      );
      expect(one, [const GeoPlace(name: 'Pune, Maharashtra, India', lat: 18.52, lon: 73.86)]);
      final seven = List.generate(7, (i) => place('Town $i', country: 'UK')).join(',');
      final five = WeatherService.parsePlaces('{"results":[$seven]}');
      expect(five, hasLength(5));
      expect(five.first.name, 'Town 0, UK');
    });

    test('geocoding skips broken entries and repeats of the same name', () {
      final places = WeatherService.parsePlaces(
        '{"results":[{"name":"No position"},${place('Singapore', admin: 'Singapore', country: 'Singapore')}]}',
      );
      expect(places.single.name, 'Singapore');
    });

    test('geocoding: bad JSON throws', () {
      expect(() => WeatherService.parsePlaces('<html>'), throwsFormatException);
      expect(() => WeatherService.parsePlaces('{"results":5}'), throwsFormatException);
    });

    test('current weather', () {
      final at = DateTime(2026, 10, 20, 15, 30);
      final r = WeatherService.parseCurrent(current, lat: 1, lon: 2, units: TempUnits.c, fetchedAt: at);
      expect(r.temperature, 24.3);
      expect(r.temperatureText, '24°C');
      expect(r.weatherCode, 2);
      expect(r.kind, WeatherKind.partly);
      expect(r.sunrise, isNull);
      expect(r.isDay, isTrue);
      expect(r.fetchedAt, at);
      expect(
        () => WeatherService.parseCurrent('{}', lat: 1, lon: 2, units: TempUnits.c, fetchedAt: at),
        throwsFormatException,
      );
    });

    test('sunrise and sunset: local wall-clock times turned into UTC with the offset of the place', () {
      const body =
          '{"utc_offset_seconds":19800,"current":{"temperature_2m":24,"weather_code":0,"is_day":1},'
          '"daily":{"time":["2026-10-27"],"sunrise":["2026-10-27T06:31"],"sunset":["2026-10-27T18:02"]}}';
      final r = WeatherService.parseCurrent(body, lat: 1, lon: 2, units: TempUnits.c, fetchedAt: DateTime(2026));
      expect(r.sunrise, DateTime.utc(2026, 10, 27, 1, 1));
      expect(r.sunset, DateTime.utc(2026, 10, 27, 12, 32));
      // Kept in the cache and read back.
      final back = WeatherReading.fromJson(r.toJson())!;
      expect(back.sunrise, r.sunrise);
      expect(back.sunset, r.sunset);
      // Broken or missing sun times are left out, never an error.
      const broken = '{"current":{"temperature_2m":24,"weather_code":0,"is_day":1},"daily":{"sunrise":[5]}}';
      final b = WeatherService.parseCurrent(broken, lat: 1, lon: 2, units: TempUnits.c, fetchedAt: DateTime(2026));
      expect(b.sunrise, isNull);
      expect(b.sunset, isNull);
    });

    test('WMO codes map to the seven kinds', () {
      expect(WeatherKind.fromCode(0), WeatherKind.clear);
      expect(WeatherKind.fromCode(1), WeatherKind.partly);
      expect(WeatherKind.fromCode(2), WeatherKind.partly);
      expect(WeatherKind.fromCode(3), WeatherKind.overcast);
      expect(WeatherKind.fromCode(45), WeatherKind.fog);
      expect(WeatherKind.fromCode(53), WeatherKind.rain);
      expect(WeatherKind.fromCode(81), WeatherKind.rain);
      expect(WeatherKind.fromCode(86), WeatherKind.snow);
      expect(WeatherKind.fromCode(99), WeatherKind.storm);
      expect(WeatherKind.fromCode(42), WeatherKind.overcast);
      expect(WeatherKind.fromCode(48), WeatherKind.fog);
      expect(WeatherKind.fromCode(63), WeatherKind.rain);
      expect(WeatherKind.fromCode(75), WeatherKind.snow);
      expect(WeatherKind.fromCode(96), WeatherKind.storm);
    });
  });

  group('WeatherService', () {
    late Directory dir;
    late JsonFileStore cache;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('homedeck_weather');
      cache = JsonFileStore(dir, 'weather_cache.json');
    });

    tearDown(() => dir.delete(recursive: true));

    test('sends only the place and units, over HTTPS, and saves the cache', () async {
      final asked = <Uri>[];
      final service = WeatherService(
        cache,
        get: (uri) async {
          asked.add(uri);
          return current;
        },
      );
      final reading = await service.fetch(lat: 18.52, lon: 73.86, units: TempUnits.f);
      expect(reading, isNotNull);
      expect(asked.single.scheme, 'https');
      expect(asked.single.host, 'api.open-meteo.com');
      expect(asked.single.queryParameters['temperature_unit'], 'fahrenheit');
      expect(asked.single.queryParameters.keys, containsAll(['latitude', 'longitude', 'current']));
      expect(asked.single.queryParameters['daily'], 'sunrise,sunset');
      final saved = await service.loadCache();
      expect(saved!.temperature, 24.3);
      expect(saved.units, TempUnits.f);
    });

    test('bad JSON or a timeout fails and keeps the cache', () async {
      final good = WeatherService(cache, get: (_) async => current);
      await good.fetch(lat: 1, lon: 2, units: TempUnits.c);
      final before = await cache.file.readAsString();

      final broken = WeatherService(cache, get: (_) async => 'not json');
      expect(await broken.fetch(lat: 1, lon: 2, units: TempUnits.c), isNull);
      final slow = WeatherService(cache, get: (_) => Future.error(TimeoutException('slow')));
      expect(await slow.fetch(lat: 1, lon: 2, units: TempUnits.c), isNull);
      expect(await cache.file.readAsString(), before);
    });

    test('city search: no internet is told apart from no matches', () async {
      final offline = WeatherService(cache, get: (_) => Future.error(const SocketException('offline')));
      expect(offline.searchCity('Pune'), throwsA(isA<WeatherNetworkException>()));
      final none = WeatherService(cache, get: (_) async => '{}');
      expect(await none.searchCity('Xyzzy'), isEmpty);
      expect(await none.searchCity('   '), isEmpty);
    });

    test('httpsGet refuses plain HTTP', () {
      expect(WeatherService.httpsGet(Uri.parse('http://api.open-meteo.com/')), throwsArgumentError);
    });

    test('httpsGet gives up after its time limit when the server never answers', () async {
      // Accepts the connection but never completes the TLS handshake.
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final held = <Socket>[];
      server.listen(held.add);
      addTearDown(() async {
        for (final s in held) {
          s.destroy();
        }
        await server.close();
      });
      final watch = Stopwatch()..start();
      await expectLater(
        WeatherService.httpsGet(
          Uri.parse('https://127.0.0.1:${server.port}/'),
          limit: const Duration(milliseconds: 300),
        ),
        throwsA(isA<TimeoutException>()),
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('a cached reading matches only the same city and units', () {
      final reading = WeatherReading(
        temperature: 20,
        units: TempUnits.c,
        weatherCode: 0,
        isDay: true,
        fetchedAt: DateTime(2026),
        lat: 18.52,
        lon: 73.86,
      );
      final settings = const AppSettings().withCity(const GeoPlace(name: 'Pune', lat: 18.52, lon: 73.86));
      expect(reading.matches(settings), isTrue);
      expect(reading.matches(settings.copyWith(units: TempUnits.f)), isFalse);
      expect(reading.matches(settings.withCity(const GeoPlace(name: 'Mumbai', lat: 19.07, lon: 72.88))), isFalse);
      expect(WeatherReading.fromJson(reading.toJson())!.matches(settings), isTrue);
    });
  });

  group('WeatherNotifier', () {
    const pune = GeoPlace(name: 'Pune', lat: 18.52, lon: 73.86);
    WeatherReading reading(double temp, {GeoPlace at = pune, TempUnits units = TempUnits.c, DateTime? when}) =>
        WeatherReading(
          temperature: temp,
          units: units,
          weatherCode: 1,
          isDay: true,
          fetchedAt: when ?? DateTime.now(),
          lat: at.lat,
          lon: at.lon,
        );

    ProviderContainer container(FakeWeatherService service, AppSettings settings) {
      final c = ProviderContainer(
        overrides: [
          weatherServiceProvider.overrideWithValue(service),
          settingsStoreProvider.overrideWithValue(MemorySettingsStore(settings)),
          initialSettingsProvider.overrideWithValue(settings),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('loads a matching cache, ignores one for another city', () async {
      final service = FakeWeatherService()..cache = reading(21, at: const GeoPlace(name: 'X', lat: 1, lon: 1));
      final c = container(service, const AppSettings().withCity(pune));
      c.read(weatherProvider);
      await pumpEventQueue();
      expect(c.read(weatherProvider).reading, isNull);

      final service2 = FakeWeatherService()..cache = reading(22);
      final c2 = container(service2, const AppSettings().withCity(pune));
      c2.read(weatherProvider);
      await pumpEventQueue();
      expect(c2.read(weatherProvider).reading!.temperature, 22);
    });

    test('fetches only when older than 30 minutes; a failure keeps the old reading as stale', () async {
      final service = FakeWeatherService()
        ..cache = reading(22, when: DateTime.now().subtract(const Duration(minutes: 5)));
      final c = container(service, const AppSettings().withCity(pune));
      c.read(weatherProvider);
      await pumpEventQueue();
      await c.read(weatherProvider.notifier).refreshIfStale();
      expect(service.fetches, 0);

      await c.read(weatherProvider.notifier).refreshIfStale(now: DateTime.now().add(const Duration(minutes: 40)));
      expect(service.fetches, 1);
      final state = c.read(weatherProvider);
      expect(state.reading!.temperature, 22);
      expect(state.lastFetchFailed, isTrue);
      expect(state.isStale(DateTime.now()), isTrue);

      service.onFetch = (lat, lon, units) => reading(25, units: units);
      await c.read(weatherProvider.notifier).refreshIfStale();
      expect(c.read(weatherProvider).reading!.temperature, 25);
      expect(c.read(weatherProvider).isStale(DateTime.now()), isFalse);
    });

    test('a reading fetched just under 30 minutes ago is refreshed by the 30-minute timer', () async {
      final fetchedAt = DateTime(2026, 10, 22, 15);
      final service = FakeWeatherService()..cache = reading(22, when: fetchedAt);
      final c = container(service, const AppSettings().withCity(pune));
      c.read(weatherProvider);
      await pumpEventQueue();
      // The timer fires 30 minutes after the fetch started; fetchedAt was stamped a few seconds later.
      await c
          .read(weatherProvider.notifier)
          .refreshIfStale(now: fetchedAt.add(const Duration(minutes: 29, seconds: 55)));
      expect(service.fetches, 1);
    });

    test('a reading younger than 29 minutes is not fetched again', () async {
      final fetchedAt = DateTime(2026, 10, 22, 15);
      final service = FakeWeatherService()..cache = reading(22, when: fetchedAt);
      final c = container(service, const AppSettings().withCity(pune));
      c.read(weatherProvider);
      await pumpEventQueue();
      await c
          .read(weatherProvider.notifier)
          .refreshIfStale(now: fetchedAt.add(const Duration(minutes: 28, seconds: 59)));
      expect(service.fetches, 0);
    });

    test('changing the units drops the old reading and fetches again', () async {
      final service = FakeWeatherService()
        ..onFetch = (lat, lon, units) => reading(units == TempUnits.f ? 75 : 24, units: units);
      final c = container(service, const AppSettings().withCity(pune));
      c.read(weatherProvider);
      await c.read(weatherProvider.notifier).refreshIfStale();
      expect(c.read(weatherProvider).reading!.temperatureText, '24°C');
      c.read(settingsProvider.notifier).update((s) => s.copyWith(units: TempUnits.f));
      await pumpEventQueue();
      expect(c.read(weatherProvider).reading!.temperatureText, '75°F');
      expect(service.fetches, 2);
    });

    test('nothing is fetched with weather off or no city', () async {
      final service = FakeWeatherService()..onFetch = (lat, lon, units) => reading(20);
      final c = container(service, const AppSettings());
      await c.read(weatherProvider.notifier).refreshIfStale();
      expect(service.fetches, 0);
    });
  });
}
