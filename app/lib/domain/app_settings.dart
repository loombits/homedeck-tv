import 'dart:convert';

/// °C or °F, stored as "c" / "f".
enum TempUnits {
  c('°C'),
  f('°F');

  const TempUnits(this.symbol);

  final String symbol;

  static TempUnits fromJson(Object? value) => value == 'f' ? f : c;
}

/// Settings → Motion effects. Null in [AppSettings.motion] means "the default for this TV".
enum MotionMode {
  full('Full'),
  reduced('Reduced');

  const MotionMode(this.label);

  final String label;

  static MotionMode? fromJson(Object? value) => switch (value) {
    'full' => full,
    'reduced' => reduced,
    _ => null,
  };
}

/// The look of HomeDeck's own screensaver (Shield): the weather sky or the plain dark clock screen, stored
/// as "sky" / "solid". The Kotlin screensaver reads the same names (DreamBackground.kt).
enum ScreensaverBackground {
  sky,
  solid;

  /// 1.2.0's "black" reads as Solid and "wallpaper" as the sky (Wallpaper was dropped in 1.2.1). Missing or unknown
  /// (also the pre-1.2.0 `screensaverUseWallpaper` switch, no longer read) reads as the sky.
  static ScreensaverBackground fromJson(Object? value) => switch (value) {
    'solid' || 'black' => solid,
    _ => sky,
  };
}

/// Settings → Screensaver, one row: HomeDeck's screensaver with the sky (Animation) or plain dark (Solid
/// background), or Device default: HomeDeck is not the TV's screensaver (`screensaverEnabled` false) and
/// the TV's own one runs.
enum ScreensaverChoice {
  animation('Animation'),
  solid('Solid background'),
  deviceDefault('Device default');

  const ScreensaverChoice(this.label);

  final String label;

  /// The next choice for OK (Animation → Solid background → Device default → Animation).
  ScreensaverChoice get next => values[(index + 1) % values.length];

  /// The background HomeDeck's screensaver uses for this choice (null for Device default).
  ScreensaverBackground? get background => switch (this) {
    animation => ScreensaverBackground.sky,
    solid => ScreensaverBackground.solid,
    deviceDefault => null,
  };

  static ScreensaverChoice of(AppSettings s) => !s.screensaverEnabled
      ? deviceDefault
      : s.screensaverBackground == ScreensaverBackground.solid
      ? solid
      : animation;
}

/// Settings → Theme: which home screen sky shows. Auto shows Christmas Wonderland in December and
/// January and the original weather sky the rest of the year; Original and Christmas always show that one.
/// Stored as "auto" / "original" / "christmas".
enum ThemeChoice {
  auto('Auto'),
  original('Original'),
  christmas('Christmas');

  const ThemeChoice(this.label);

  final String label;

  /// The next choice for OK (Auto → Original → Christmas → Auto).
  ThemeChoice get next => values[(index + 1) % values.length];

  /// Missing or unknown reads as Auto.
  static ThemeChoice fromJson(Object? value) => switch (value) {
    'original' => original,
    'christmas' => christmas,
    _ => auto,
  };
}

/// Which wallpaper is shown: one drawn in code, or the copy of a picture from TV storage.
sealed class WallpaperRef {
  const WallpaperRef();

  Map<String, Object> toJson();

  static WallpaperRef fromJson(Object? json) {
    if (json is Map && json['type'] == 'file' && json['name'] is String) {
      return FileWallpaper(json['name'] as String, revision: (json['rev'] as num?)?.toInt() ?? 0);
    }
    if (json is Map && json['type'] == 'builtin' && json['id'] is String) return BuiltInWallpaper(json['id'] as String);
    return const BuiltInWallpaper(BuiltInWallpaper.defaultId);
  }
}

final class BuiltInWallpaper extends WallpaperRef {
  const BuiltInWallpaper(this.id);

  static const defaultId = 'gradient-1';

  final String id;

  @override
  Map<String, Object> toJson() => {'type': 'builtin', 'id': id};

  @override
  bool operator ==(Object other) => other is BuiltInWallpaper && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// [revision] goes up with every new pick, so the home screen reloads a file that kept its name.
final class FileWallpaper extends WallpaperRef {
  const FileWallpaper(this.name, {this.revision = 0});

  final String name;
  final int revision;

  @override
  Map<String, Object> toJson() => {'type': 'file', 'name': name, 'rev': revision};

  @override
  bool operator ==(Object other) => other is FileWallpaper && other.name == name && other.revision == revision;

  @override
  int get hashCode => Object.hash(name, revision);
}

/// A place picked in the city search.
class GeoPlace {
  const GeoPlace({required this.name, required this.lat, required this.lon});

  /// "Pune, Maharashtra, India".
  final String name;
  final double lat;
  final double lon;

  @override
  bool operator ==(Object other) => other is GeoPlace && other.name == name && other.lat == lat && other.lon == lon;

  @override
  int get hashCode => Object.hash(name, lat, lon);

  @override
  String toString() => 'GeoPlace($name, $lat, $lon)';
}

const _keep = Object();

/// Everything in `settings.json` (design/technical/data-storage.md). Immutable. The Kotlin screensaver
/// reads the same file, so key names are part of the contract.
class AppSettings {
  const AppSettings({
    this.firstRunDone = false,
    this.wallpaper = const BuiltInWallpaper(BuiltInWallpaper.defaultId),
    this.dim = 40,
    this.weatherOn = false,
    this.weatherCity,
    this.weatherLat,
    this.weatherLon,
    this.units = TempUnits.c,
    this.showDate = true,
    this.screensaverEnabled = false,
    this.screensaverBackground = ScreensaverBackground.sky,
    this.previousScreensaverComponent,
    this.motion,
    this.theme = ThemeChoice.auto,
  });

  static const schema = 1;
  static const maxDim = 80;

  final bool firstRunDone;
  final WallpaperRef wallpaper;

  /// 0–80, step 10.
  final int dim;
  final bool weatherOn;
  final String? weatherCity;
  final double? weatherLat;
  final double? weatherLon;
  final TempUnits units;
  final bool showDate;
  final bool screensaverEnabled;
  final ScreensaverBackground screensaverBackground;
  final String? previousScreensaverComponent;
  final MotionMode? motion;
  final ThemeChoice theme;

  bool get hasCity => weatherCity != null && weatherLat != null && weatherLon != null;

  /// Weather is shown only when switched on and a city is set.
  bool get showWeather => weatherOn && hasCity;

  AppSettings copyWith({
    bool? firstRunDone,
    WallpaperRef? wallpaper,
    int? dim,
    bool? weatherOn,
    TempUnits? units,
    bool? showDate,
    bool? screensaverEnabled,
    ScreensaverBackground? screensaverBackground,
    Object? previousScreensaverComponent = _keep,
    Object? motion = _keep,
    ThemeChoice? theme,
  }) => AppSettings(
    firstRunDone: firstRunDone ?? this.firstRunDone,
    wallpaper: wallpaper ?? this.wallpaper,
    dim: dim == null ? this.dim : _clampDim(dim),
    weatherOn: weatherOn ?? this.weatherOn,
    weatherCity: weatherCity,
    weatherLat: weatherLat,
    weatherLon: weatherLon,
    units: units ?? this.units,
    showDate: showDate ?? this.showDate,
    screensaverEnabled: screensaverEnabled ?? this.screensaverEnabled,
    screensaverBackground: screensaverBackground ?? this.screensaverBackground,
    previousScreensaverComponent: identical(previousScreensaverComponent, _keep)
        ? this.previousScreensaverComponent
        : previousScreensaverComponent as String?,
    motion: identical(motion, _keep) ? this.motion : motion as MotionMode?,
    theme: theme ?? this.theme,
  );

  /// Sets the weather city and turns the weather on.
  AppSettings withCity(GeoPlace place) => AppSettings(
    firstRunDone: firstRunDone,
    wallpaper: wallpaper,
    dim: dim,
    weatherOn: true,
    weatherCity: place.name,
    weatherLat: place.lat,
    weatherLon: place.lon,
    units: units,
    showDate: showDate,
    screensaverEnabled: screensaverEnabled,
    screensaverBackground: screensaverBackground,
    previousScreensaverComponent: previousScreensaverComponent,
    motion: motion,
    theme: theme,
  );

  static int _clampDim(int value) => (value.clamp(0, maxDim) ~/ 10) * 10;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'firstRunDone': firstRunDone,
    'wallpaper': wallpaper.toJson(),
    'dim': dim,
    'weatherOn': weatherOn,
    'weatherCity': weatherCity,
    'weatherLat': weatherLat,
    'weatherLon': weatherLon,
    'units': units.name,
    'showDate': showDate,
    'screensaverEnabled': screensaverEnabled,
    'screensaverBackground': screensaverBackground.name,
    'previousScreensaverComponent': previousScreensaverComponent,
    'motion': motion?.name,
    'theme': theme.name,
  };

  /// Tolerant read: a newer schema gives null (caller uses defaults); missing or wrong-typed keys take
  /// their default; unknown keys are ignored.
  static AppSettings? fromJson(Map<String, Object?> json) {
    final version = json['schema'];
    if (version is! int || version > schema) return null;
    bool flag(String key, bool fallback) => json[key] is bool ? json[key] as bool : fallback;
    double? number(String key) => (json[key] is num) ? (json[key] as num).toDouble() : null;
    final city = json['weatherCity'];
    final lat = number('weatherLat');
    final lon = number('weatherLon');
    final hasCity = city is String && city.isNotEmpty && lat != null && lon != null;
    final previous = json['previousScreensaverComponent'];
    return AppSettings(
      firstRunDone: flag('firstRunDone', false),
      wallpaper: WallpaperRef.fromJson(json['wallpaper']),
      dim: json['dim'] is num ? _clampDim((json['dim'] as num).round()) : 40,
      weatherOn: hasCity && flag('weatherOn', true),
      weatherCity: hasCity ? city : null,
      weatherLat: hasCity ? lat : null,
      weatherLon: hasCity ? lon : null,
      units: TempUnits.fromJson(json['units']),
      showDate: flag('showDate', true),
      screensaverEnabled: flag('screensaverEnabled', false),
      screensaverBackground: ScreensaverBackground.fromJson(json['screensaverBackground']),
      previousScreensaverComponent: previous is String && previous.isNotEmpty ? previous : null,
      motion: MotionMode.fromJson(json['motion']),
      theme: ThemeChoice.fromJson(json['theme']),
    );
  }

  @override
  bool operator ==(Object other) => other is AppSettings && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}
