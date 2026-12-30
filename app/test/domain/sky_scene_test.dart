import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/sky_scene.dart';
import 'package:homedeck/domain/weather_reading.dart';

WeatherReading reading(int code, {required DateTime at, bool isDay = true, DateTime? sunrise, DateTime? sunset}) =>
    WeatherReading(
      temperature: 20,
      units: TempUnits.c,
      weatherCode: code,
      isDay: isDay,
      fetchedAt: at,
      lat: 1,
      lon: 2,
      sunrise: sunrise,
      sunset: sunset,
    );

void main() {
  final rise = DateTime.utc(2026, 10, 27, 7, 0);
  final set = DateTime.utc(2026, 10, 27, 18, 0);
  SkyTime at(int hour, [int minute = 0]) =>
      SkyScene.timeOf(DateTime.utc(2026, 10, 27, hour, minute), sunrise: rise, sunset: set);

  group('weather code to scene', () {
    test('every WMO group picks its sky', () {
      final now = DateTime.utc(2026, 10, 27, 12);
      SkyScene scene(int code) => SkyScene.of(reading(code, at: now, sunrise: rise, sunset: set), now);
      expect(scene(0).kind, WeatherKind.clear);
      expect(scene(1).kind, WeatherKind.partly);
      expect(scene(2).kind, WeatherKind.partly);
      expect(scene(3).kind, WeatherKind.overcast);
      expect(scene(48).kind, WeatherKind.fog);
      expect(scene(55).kind, WeatherKind.rain);
      expect(scene(63).kind, WeatherKind.rain);
      expect(scene(80).kind, WeatherKind.rain);
      expect(scene(73).kind, WeatherKind.snow);
      expect(scene(85).kind, WeatherKind.snow);
      expect(scene(95).kind, WeatherKind.storm);
      expect(scene(12).kind, WeatherKind.overcast);
    });

    test('drizzle draws half the rain, heavy rain 1.3x', () {
      expect(WeatherKind.rainAmount(51), .5);
      expect(WeatherKind.rainAmount(57), .5);
      expect(WeatherKind.rainAmount(63), 1);
      expect(WeatherKind.rainAmount(65), 1.3);
      expect(WeatherKind.rainAmount(82), 1.3);
    });

    test('no reading, or one older than 3 hours, shows the clear sky for the time of day', () {
      final noon = DateTime.utc(2026, 10, 27, 12);
      expect(SkyScene.of(null, noon).kind, WeatherKind.clear);
      final old = reading(63, at: noon.subtract(const Duration(hours: 4)), sunrise: rise, sunset: set);
      final scene = SkyScene.of(old, noon);
      expect(scene.kind, WeatherKind.clear);
      expect(scene.time, SkyTime.day);
      expect(SkyScene.of(reading(63, at: noon.subtract(const Duration(hours: 2))), noon).kind, WeatherKind.rain);
    });
  });

  group('time of day', () {
    test('sunrise and sunset last 45 minutes either side', () {
      expect(at(6, 14), SkyTime.night);
      expect(at(6, 15), SkyTime.sunrise);
      expect(at(7, 45), SkyTime.sunrise);
      expect(at(7, 46), SkyTime.day);
      expect(at(12), SkyTime.day);
      expect(at(17, 15), SkyTime.sunset);
      expect(at(18, 45), SkyTime.sunset);
      expect(at(18, 46), SkyTime.night);
      expect(at(23), SkyTime.night);
      expect(at(2), SkyTime.night);
    });

    test("an older day's sun times still work (moved to today)", () {
      final now = DateTime.utc(2026, 10, 30, 12);
      expect(SkyScene.timeOf(now, sunrise: rise, sunset: set), SkyTime.day);
      expect(SkyScene.timeOf(DateTime.utc(2026, 10, 30, 18, 20), sunrise: rise, sunset: set), SkyTime.sunset);
      expect(SkyScene.timeOf(DateTime.utc(2026, 10, 31, 3), sunrise: rise, sunset: set), SkyTime.night);
    });

    test('sun times more than 7 days old are ignored (hour rule)', () {
      final later = DateTime(2026, 11, 10, 21);
      expect(SkyScene.timeOf(later, sunrise: rise, sunset: set), SkyTime.night);
      final noon = DateTime(2026, 11, 10, 12);
      // 12:00 local would be within 45 min of nothing; the 7 AM-7 PM rule says day.
      expect(SkyScene.timeOf(noon, sunrise: DateTime.utc(2026, 10, 27, 11, 50), sunset: set), SkyTime.day);
    });

    test('without sun times: is_day from a fresh reading, otherwise the local hour', () {
      expect(SkyScene.timeOf(DateTime(2026, 10, 27, 23), isDay: true), SkyTime.day);
      expect(SkyScene.timeOf(DateTime(2026, 10, 27, 12), isDay: false), SkyTime.night);
      expect(SkyScene.timeOf(DateTime(2026, 10, 27, 12)), SkyTime.day);
      expect(SkyScene.timeOf(DateTime(2026, 10, 27, 21)), SkyTime.night);
      final now = DateTime(2026, 10, 27, 12);
      final stale = reading(0, at: now.subtract(const Duration(minutes: 90)), isDay: false);
      expect(SkyScene.of(stale, now).time, SkyTime.day);
      final fresh = reading(0, at: now.subtract(const Duration(minutes: 10)), isDay: false);
      expect(SkyScene.of(fresh, now).time, SkyTime.night);
    });
  });

  group('birds and moon', () {
    test('bird slots per scene', () {
      int birds(WeatherKind kind, [SkyTime time = SkyTime.day]) => SkyScene(kind: kind, time: time).birdSlots;
      expect(birds(WeatherKind.clear), 5);
      expect(birds(WeatherKind.partly), 5);
      expect(birds(WeatherKind.partly, SkyTime.sunset), 5);
      expect(birds(WeatherKind.clear, SkyTime.sunrise), 5);
      expect(birds(WeatherKind.overcast), 3);
      expect(birds(WeatherKind.rain), 2);
      expect(birds(WeatherKind.snow), 2);
      expect(birds(WeatherKind.fog), 2);
      expect(birds(WeatherKind.storm), 0);
      expect(birds(WeatherKind.clear, SkyTime.night), 0);
    });

    test('the moon phase is only set at night; south of the equator the moon is mirrored', () {
      final noon = DateTime.utc(2026, 10, 27, 12);
      final day = SkyScene.of(reading(0, at: noon, sunrise: rise, sunset: set), noon);
      expect(day.moonPhase, .5);
      expect(day.southern, isFalse);
      // Day scenes stay equal from one day to the next (no daily redraw).
      final nextNoon = noon.add(const Duration(days: 1));
      expect(SkyScene.of(reading(0, at: nextNoon, sunrise: rise, sunset: set), nextNoon), day);
      final night = DateTime.utc(2026, 10, 27, 22);
      final south = WeatherReading(
        temperature: 20,
        units: TempUnits.c,
        weatherCode: 0,
        isDay: false,
        fetchedAt: night,
        lat: -33.9,
        lon: 151.2,
        sunrise: rise,
        sunset: set,
      );
      expect(SkyScene.of(south, night).southern, isTrue);
      expect(SkyScene.of(reading(0, at: night, sunrise: rise, sunset: set), night).southern, isFalse);
    });

    test('moon phase from the date', () {
      // Known moons: full on 5 Nov 2025 1:19 PM UTC, new on 20 Nov 2025 6:47 AM UTC.
      expect(SkyScene.moonPhaseOf(DateTime.utc(2025, 11, 5, 13, 19)), closeTo(.5, .03));
      final newMoon = SkyScene.moonPhaseOf(DateTime.utc(2025, 11, 20, 6, 47));
      expect(newMoon < .03 || newMoon > .97, isTrue);
      final phase = SkyScene.of(null, DateTime.utc(2026, 10, 27)).moonPhase;
      expect(phase * SkyScene.moonSteps, closeTo((phase * SkyScene.moonSteps).roundToDouble(), 1e-9));
    });
  });
}
