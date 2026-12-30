import 'app_settings.dart';

/// The home screen's sky: the original weather sky or Christmas Wonderland.
enum HomeTheme {
  original,
  christmas;

  /// The sky for [choice] at [now] (local time): Auto is Christmas for all of December.
  static HomeTheme of(ThemeChoice choice, DateTime now) => switch (choice) {
    ThemeChoice.original => original,
    ThemeChoice.christmas => christmas,
    ThemeChoice.auto => now.month == DateTime.december ? christmas : original,
  };
}
