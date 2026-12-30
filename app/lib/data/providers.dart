import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_entry.dart';
import '../domain/device_type.dart';
import '../domain/layout_state.dart';
import '../platform/launcher_channel.dart';
import '../platform/package_events.dart';
import 'apps_repository.dart';
import 'layout_store.dart';

final launcherChannelProvider = Provider<LauncherChannel>((ref) => LauncherChannel());

final packageEventsProvider = Provider<PackageEvents>((ref) => PackageEvents());

final appsRepositoryProvider = Provider<AppsRepository>((ref) => AppsRepository(ref.watch(launcherChannelProvider)));

/// Needs the app's files folder, so `main.dart` (and tests) override it.
final layoutStoreProvider = Provider<LayoutStore>((ref) => throw UnimplementedError('Override in main()'));

final deviceProvider = FutureProvider<DeviceType>((ref) => ref.watch(launcherChannelProvider).deviceType());

/// Installed visible apps merged with the saved layout. Errors only when the app list cannot be read;
/// no automatic retry, the home screen offers "Press OK to try again".
final appsProvider = AsyncNotifierProvider<AppsNotifier, AppsSnapshot>(AppsNotifier.new, retry: (_, _) => null);

/// Tile picture, loaded only while a tile that shows it is built.
final tileArtProvider = FutureProvider.autoDispose.family<TileArt?, AppEntry>(
  (ref, app) => ref.watch(appsRepositoryProvider).art(app),
);

/// The current time, updated exactly on each minute boundary.
final clockProvider = StreamProvider<DateTime>((ref) {
  final controller = StreamController<DateTime>();
  Timer? timer;
  void tick() {
    final now = DateTime.now();
    controller.add(now);
    final untilNextMinute = 60000 - (now.second * 1000 + now.millisecond);
    timer = Timer(Duration(milliseconds: untilNextMinute + 20), tick);
  }

  tick();
  ref.onDispose(() {
    timer?.cancel();
    controller.close();
  });
  return controller.stream;
});

class AppsLoadException implements Exception {
  const AppsLoadException();
}

class AppsNotifier extends AsyncNotifier<AppsSnapshot> {
  AppsRepository get _repository => ref.read(appsRepositoryProvider);
  LayoutStore get _store => ref.read(layoutStoreProvider);

  @override
  Future<AppsSnapshot> build() async {
    final events = ref.watch(packageEventsProvider).stream.listen(_onPackageEvent);
    ref.onDispose(events.cancel);
    final snapshot = await _load(await _store.load());
    if (snapshot == null) throw const AppsLoadException();
    return snapshot;
  }

  void retry() => ref.invalidateSelf();

  void pin(String package) => _update((layout) => layout.pin(package));

  void unpin(String package) => _update((layout) => layout.unpin(package));

  void hide(String package) => _update((layout) => layout.hide(package));

  void unhide(String package) => _update((layout) => layout.unhide(package));

  /// Replaces the whole layout (Move mode drop). Packages that disappeared meanwhile are dropped.
  void setLayout(LayoutState layout) => _update((_) => layout);

  void _update(LayoutState Function(LayoutState) change) {
    final current = state.value;
    if (current == null) return;
    final next = _repository.merge(change(current.layout), current.apps.values);
    if (next == current.layout) return;
    state = AsyncData(AppsSnapshot(current.apps, next));
    _store.save(next);
  }

  /// Merges with the installed apps and saves the layout if the merge changed it. Null if listing failed.
  Future<AppsSnapshot?> _load(LayoutState saved) async {
    final snapshot = await _repository.load(saved);
    if (snapshot != null && snapshot.layout != saved) _store.save(snapshot.layout);
    return snapshot;
  }

  /// Re-lists on any install, uninstall or update. A failed re-list keeps what is on screen.
  Future<void> _onPackageEvent(PackageEvent event) async {
    if (event.kind != PackageEventKind.added) _repository.evict(event.package);
    final saved = state.value?.layout ?? await _store.load();
    final snapshot = await _load(saved);
    if (snapshot != null && ref.mounted) state = AsyncData(snapshot);
  }
}
