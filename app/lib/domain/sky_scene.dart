import 'weather_reading.dart';

/// The part of the day the home screen sky shows.
enum SkyTime { day, sunrise, sunset, night }

/// How much the sky draws per frame. Light drops the farthest cloud layer and half the particles
/// (Fire TV, or any TV whose frames turn out slow).
enum SkyTier { full, light }

/// What the weather sky shows: the weather, the time of day, how much rain and the moon's phase.
/// Pure data; [SkyScene.of] picks it from the last weather reading and the clock.
class SkyScene {
  const SkyScene({
    required this.kind,
    required this.time,
    this.rainAmount = 1,
    this.moonPhase = 0.5,
    this.southern = false,
  });

  /// Sunrise and sunset scenes last from 45 minutes before the event to 45 minutes after.
  static const twilight = Duration(minutes: 45);

  /// A reading older than this no longer decides the weather (offline for hours): the sky goes clear.
  static const trustReadingFor = Duration(hours: 3);

  /// `is_day` from a reading older than this is ignored (the hour has moved on).
  static const trustIsDayFor = Duration(hours: 1);

  /// The moon's phase is rounded to 1/32 (about a day), so the night sky is redrawn at most daily.
  static const moonSteps = 32;

  /// Sun times further than this from now (a very old cache) are ignored; the hour rule decides.
  static const trustSunTimesFor = Duration(days: 7);

  final WeatherKind kind;
  final SkyTime time;

  /// Rain drop count factor: 0.5 drizzle, 1 rain, 1.3 heavy rain.
  final double rainAmount;

  /// 0 = new moon, 0.25 = first quarter, 0.5 = full, 0.75 = last quarter. Only set at night (0.5
  /// otherwise), so day scenes do not change, and get redrawn, as the moon moves on.
  final double moonPhase;

  /// South of the equator the moon is seen the other way round (lit on the left while waxing).
  final bool southern;

  bool get isNight => time == SkyTime.night;

  /// Birds in the sky (flying slots; 2-4 are usually in view): 5 on clear or partly cloudy skies, 3 when
  /// overcast, 2 in rain, snow or fog, none in a storm or at night.
  int get birdSlots {
    if (isNight) return 0;
    return switch (kind) {
      WeatherKind.clear || WeatherKind.partly => 5,
      WeatherKind.overcast => 3,
      WeatherKind.rain || WeatherKind.snow || WeatherKind.fog => 2,
      WeatherKind.storm => 0,
    };
  }

  /// The scene for [now]. Without a usable reading (weather off, no city, offline for hours) it is the
  /// clear sky for the time of day.
  static SkyScene of(WeatherReading? reading, DateTime now) {
    final age = reading == null ? null : now.difference(reading.fetchedAt).abs();
    final usable = reading != null && age! < trustReadingFor;
    final time = timeOf(
      now,
      sunrise: reading?.sunrise,
      sunset: reading?.sunset,
      isDay: reading != null && age! < trustIsDayFor ? reading.isDay : null,
    );
    final night = time == SkyTime.night;
    return SkyScene(
      kind: usable ? reading.kind : WeatherKind.clear,
      time: time,
      rainAmount: usable ? WeatherKind.rainAmount(reading.weatherCode) : 1,
      moonPhase: night ? (moonPhaseOf(now) * moonSteps).round() % moonSteps / moonSteps : 0.5,
      southern: night && reading != null && reading.lat < 0,
    );
  }

  /// Sunrise / sunset within [twilight] of the event, otherwise day or night. The events may be from an
  /// earlier day (an old reading): they are moved by whole days to the ones nearest [now]; times over
  /// [trustSunTimesFor] away are ignored. Without them, [isDay] decides, and without that the local hour
  /// (day from 7 AM to 7 PM).
  static SkyTime timeOf(DateTime now, {DateTime? sunrise, DateTime? sunset, bool? isDay}) {
    if (sunrise != null &&
        sunset != null &&
        now.difference(sunrise).abs() <= trustSunTimesFor &&
        now.difference(sunset).abs() <= trustSunTimesFor) {
      final rise = _nearest(sunrise, now);
      final set = _nearest(sunset, now);
      if (now.difference(rise).abs() <= twilight) return SkyTime.sunrise;
      if (now.difference(set).abs() <= twilight) return SkyTime.sunset;
      // Day when the last sunrise came after the last sunset.
      return _latest(rise, now).isAfter(_latest(set, now)) ? SkyTime.day : SkyTime.night;
    }
    if (isDay != null) return isDay ? SkyTime.day : SkyTime.night;
    final hour = now.toLocal().hour;
    return hour >= 7 && hour < 19 ? SkyTime.day : SkyTime.night;
  }

  static DateTime _nearest(DateTime event, DateTime now) =>
      event.add(Duration(days: (now.difference(event).inMinutes / Duration.minutesPerDay).round()));

  static DateTime _latest(DateTime event, DateTime now) =>
      event.isAfter(now) ? event.subtract(const Duration(days: 1)) : event;

  /// The moon's phase on [when], from the mean synodic month and the new moon of 6 Jan 2000, 6:14 PM UTC.
  /// Accurate to about a day, which is all a drawing needs; no network.
  static double moonPhaseOf(DateTime when) {
    const synodicDays = 29.530588853;
    final days = when.toUtc().difference(DateTime.utc(2000, 1, 6, 18, 14)).inMinutes / Duration.minutesPerDay;
    return (days / synodicDays) % 1;
  }

  @override
  bool operator ==(Object other) =>
      other is SkyScene &&
      other.kind == kind &&
      other.time == time &&
      other.rainAmount == rainAmount &&
      other.moonPhase == moonPhase &&
      other.southern == southern;

  @override
  int get hashCode => Object.hash(kind, time, rainAmount, moonPhase, southern);

  @override
  String toString() =>
      'SkyScene(${kind.name}, ${time.name}, rain $rainAmount, moon $moonPhase${southern ? ', south' : ''})';
}
