import 'dart:typed_data';

import '../domain/app_entry.dart';
import '../domain/banner_shape.dart';
import '../domain/layout_state.dart';
import '../domain/order_merger.dart';
import '../platform/launcher_channel.dart';
import 'lru_cache.dart';

const homeDeckPackage = 'com.loombits.homedeck';

/// The picture shown for an app: a wide banner, or an icon to centre on a plain tile.
class TileArt {
  const TileArt(this.bytes, {required this.wide});

  final Uint8List bytes;
  final bool wide;
}

/// Installed apps joined with the saved layout.
class AppsSnapshot {
  const AppsSnapshot(this.apps, this.layout);

  final Map<String, AppEntry> apps;
  final LayoutState layout;
}

/// Wraps [LauncherChannel]: lists apps and merges them with the layout, and loads tile pictures through an
/// LRU cache. The same bytes object is handed out on every hit, so Flutter's image cache reuses the decoded
/// picture too. A package's entry is dropped only when it is updated or removed ([evict]).
class AppsRepository {
  AppsRepository(this._channel, {int cacheSize = 120}) : _art = _ArtCache(cacheSize);

  final LauncherChannel _channel;
  final _ArtCache _art;

  /// Null when the app list could not be read at all.
  Future<AppsSnapshot?> load(LayoutState saved) async {
    final installed = await _channel.listApps();
    if (installed == null) return null;
    final apps = {
      for (final app in installed)
        if (app.packageName != homeDeckPackage) app.packageName: app,
    };
    return AppsSnapshot(apps, merge(saved, apps.values));
  }

  LayoutState merge(LayoutState layout, Iterable<AppEntry> apps) =>
      OrderMerger.merge(layout, apps.toList(), selfPackage: homeDeckPackage);

  /// Banner when the app has a wide one, otherwise its icon. Null if neither can be loaded.
  Future<TileArt?> art(AppEntry app) {
    final cached = _art[app.packageName];
    if (cached != null) return cached;
    final loading = _loadArt(app);
    _art[app.packageName] = loading;
    loading.then((art) {
      if (art == null && _art[app.packageName] == loading) _art.remove(app.packageName);
    });
    return loading;
  }

  Future<TileArt?> _loadArt(AppEntry app) async {
    if (app.hasBanner) {
      final banner = await _channel.loadBanner(app.packageName);
      if (banner != null && BannerShape.isWidePng(banner)) return TileArt(banner, wide: true);
    }
    final icon = await _channel.loadIcon(app.packageName);
    return icon == null ? null : TileArt(icon, wide: false);
  }

  void evict(String package) => _art.remove(package);

  Future<bool> launch(String package) => _channel.launchApp(package);

  Future<bool> openAppInfo(String package) => _channel.openAppInfo(package);

  Future<bool> requestUninstall(String package) => _channel.requestUninstall(package);
}

typedef _ArtCache = LruCache<String, Future<TileArt?>>;
