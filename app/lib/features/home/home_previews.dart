import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import '../../domain/sky_scene.dart';
import '../../domain/weather_reading.dart';
import '../../ui/hd_theme.dart';
import '../../ui/hd_tokens.dart';
import 'app_tile.dart';
import 'built_in_wallpapers.dart';
import 'sky/weather_sky.dart';
import 'top_shelf.dart';
import 'wallpaper_layer.dart';

// Widget previews (`flutter widget-preview start`) in a 1920x1080 frame, focused and unfocused.
// Only provider-free views are previewed: the previewer runs on the web, without the platform channel.

const tvFrame = Size(1920, 1080);

Widget _onTv(Widget child, {double top = 400}) => Theme(
  data: HdTheme.dark(),
  child: Material(
    color: HdTokens.background,
    child: Stack(
      children: [
        Positioned.fill(
          child: WallpaperView(picture: BuiltInWallpaperView(spec: BuiltInWallpaperSpec.all.first)),
        ),
        Positioned(left: HdTokens.contentLeft, top: top, child: child),
      ],
    ),
  ),
);

@Preview(name: 'Tile - unfocused', group: 'Home', size: tvFrame)
Widget tileUnfocused() => _onTv(const TileFrame(child: AppTileContent(label: 'Netflix', art: null)));

@Preview(name: 'Tile - focused', group: 'Home', size: tvFrame)
Widget tileFocused() => _onTv(const TileFrame(focused: true, child: AppTileContent(label: 'Netflix', art: null)));

@Preview(name: 'Tile - lifted (Move mode)', group: 'Home', size: tvFrame)
Widget tileLifted() => _onTv(const TileFrame(lifted: true, child: AppTileContent(label: 'Netflix', art: null)));

@Preview(name: 'Gear tile - focused', group: 'Home', size: tvFrame)
Widget gearFocused() => _onTv(const GearTile(focused: true));

@Preview(name: 'Top shelf - Settings', group: 'Home', size: tvFrame)
Widget shelfSettings() => _onTv(const ShelfView(name: 'Settings', art: null), top: HdTokens.marginV);

@Preview(name: 'Weather sky - partly cloudy day', group: 'Home', size: tvFrame)
Widget skyPartlyDay() => const SkyView(
  scene: SkyScene(kind: WeatherKind.partly, time: SkyTime.day),
  animate: false,
);

@Preview(name: 'Weather sky - sunset', group: 'Home', size: tvFrame)
Widget skySunset() => const SkyView(
  scene: SkyScene(kind: WeatherKind.partly, time: SkyTime.sunset),
  animate: false,
);

@Preview(name: 'Weather sky - clear night', group: 'Home', size: tvFrame)
Widget skyNight() => const SkyView(
  scene: SkyScene(kind: WeatherKind.clear, time: SkyTime.night),
  animate: false,
);

@Preview(name: 'Built-in wallpapers', group: 'Settings', size: tvFrame)
Widget builtInWallpapers() => Wrap(
  spacing: 24,
  runSpacing: 24,
  children: [
    for (final spec in BuiltInWallpaperSpec.all)
      SizedBox(width: 600, height: 338, child: BuiltInWallpaperView(spec: spec)),
  ],
);
