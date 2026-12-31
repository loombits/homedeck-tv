import 'app_settings.dart';

/// The home screen's sky: the original weather sky or Christmas Wonderland.
enum HomeTheme {
  original,
  christmas;

  /// The sky for [choice] at [now] (local time): Auto is Christmas from 1 December to the end of
  /// 31 January.
  static HomeTheme of(ThemeChoice choice, DateTime now) => switch (choice) {
    ThemeChoice.original => original,
    ThemeChoice.christmas => christmas,
    ThemeChoice.auto => now.month == DateTime.december || now.month == DateTime.january ? christmas : original,
  };
}
