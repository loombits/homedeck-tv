import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_providers.dart';
import '../../domain/home_theme.dart';
import 'christmas/christmas_sky.dart';
import 'sky/weather_sky.dart';

/// The home screen's background: the original weather sky or Christmas Wonderland, from Settings → Theme
/// (Auto: Christmas Wonderland in December and January).
class HomeBackground extends ConsumerWidget {
  const HomeBackground({super.key, this.paused = false});

  /// The grid is open: the sky holds still under its dark overlay.
  final bool paused;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(homeThemeProvider)) {
    HomeTheme.original => WeatherSky(paused: paused),
    HomeTheme.christmas => ChristmasSky(paused: paused),
  };
}
