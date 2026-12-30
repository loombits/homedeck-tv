import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_providers.dart';
import '../../domain/app_settings.dart';
import 'built_in_wallpapers.dart';

/// Full-screen background from the settings: the chosen wallpaper, the dim level and the two fixed
/// scrims. Shown behind Settings and the first-run screens (Home shows the weather sky).
class WallpaperLayer extends ConsumerWidget {
  const WallpaperLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallpaper = ref.watch(settingsProvider.select((s) => s.wallpaper));
    final dim = ref.watch(settingsProvider.select((s) => s.dim));
    final Widget picture = switch (wallpaper) {
      BuiltInWallpaper(:final id) => BuiltInWallpaperView(spec: BuiltInWallpaperSpec.byId(id)),
      FileWallpaper(:final revision) => Image.file(
        ref.watch(settingsStoreProvider).wallpaperFile,
        key: ValueKey(revision),
        fit: BoxFit.cover,
        cacheWidth: 1920,
        gaplessPlayback: true,
        // Missing or damaged copy: the first built-in gradient, with no error shown.
        errorBuilder: (_, _, _) => BuiltInWallpaperView(spec: BuiltInWallpaperSpec.all.first),
      ),
    };
    return WallpaperView(picture: picture, dim: dim / 100);
  }
}

/// Visual part of [WallpaperLayer], free of providers so it can be previewed.
class WallpaperView extends StatelessWidget {
  const WallpaperView({super.key, required this.picture, this.dim = 0.4});

  final Widget picture;
  final double dim;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: picture),
          ColoredBox(color: Color.fromRGBO(0, 0, 0, dim)),
          // Behind the clock: black 45% fading out from the top-right corner.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topRight,
                radius: 0.8,
                colors: [Color(0x73000000), Color(0x00000000)],
              ),
            ),
          ),
          // Behind the dock and grid: black 0% to 60% over the lower half.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.45, 1],
                colors: [Color(0x00000000), Color(0x99000000)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
