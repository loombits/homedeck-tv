import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/apps_repository.dart';
import '../../data/providers.dart';
import '../../data/settings_providers.dart';
import '../../domain/app_entry.dart';
import '../../domain/layout_state.dart';
import '../../ui/hd_toast.dart';
import '../../ui/hd_tokens.dart';
import '../app_menu/app_options_menu.dart';
import '../app_menu/long_press_detector.dart';
import '../app_menu/move_mode_controller.dart';
import '../settings/settings_screen.dart';
import 'grid_navigation.dart';
import 'home_content.dart';
import 'home_background.dart';

/// The home screen: weather sky, clock corner, top shelf, favourites dock and the app grid that slides up.
/// One focus node takes every remote key; [GridNavigation] decides where the highlight goes.
/// Also fetches the weather when it appears (and every 30 minutes while it stays in front), and plays
/// the entrance (Full motion) on start and each time HomeDeck comes back to the front.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with SingleTickerProviderStateMixin {
  final _focusNode = FocusNode(debugLabel: 'home');
  final _toast = ToastController();
  final _dockScroll = ScrollController();
  final _gridScroll = ScrollController();
  late final _scrolls = Listenable.merge([_dockScroll, _gridScroll]);
  late final _okKey = LongPressDetector(onPress: _activate, onLongPress: _openOptions);
  late final _entrance = AnimationController(vsync: this, duration: EntranceRise.total, value: 1);
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<void>? _homeSub;
  Timer? _weatherTimer;
  bool _wasAway = false;
  bool _enteredOnce = false;

  HomePos? _pos;
  int _lastDock = 0;
  MoveModeController? _move;
  bool _held = false;
  bool _retryFocused = true;

  static final _arrows = {
    LogicalKeyboardKey.arrowUp: NavDirection.up,
    LogicalKeyboardKey.arrowDown: NavDirection.down,
    LogicalKeyboardKey.arrowLeft: NavDirection.left,
    LogicalKeyboardKey.arrowRight: NavDirection.right,
  };

  @override
  void initState() {
    super.initState();
    _homeSub = ref.read(launcherChannelProvider).homePressed.listen((_) => _onHomePressed());
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    ref.listenManual(appsProvider, _onAppsChanged, fireImmediately: true);
    _startWeather();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _weatherTimer?.cancel();
    _entrance.dispose();
    _dockScroll.dispose();
    _gridScroll.dispose();
    _homeSub?.cancel();
    _okKey.cancel();
    _toast.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Weather: fetch now if the last reading is older than 30 minutes, then every 30 minutes.
  void _startWeather() {
    _weatherTimer?.cancel();
    final weather = ref.read(weatherProvider.notifier);
    unawaited(weather.refreshIfStale());
    _weatherTimer = Timer.periodic(WeatherNotifier.refreshEvery, (_) => unawaited(weather.refreshIfStale()));
  }

  /// Nothing runs while another app is in front: the weather timer stops, and coming back fetches the
  /// weather if it is old and plays the entrance.
  void _onLifecycle(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused || AppLifecycleState.detached:
        _wasAway = true;
        _weatherTimer?.cancel();
        _weatherTimer = null;
        _okKey.cancel();
        if (_held) setState(() => _held = false);
      case AppLifecycleState.resumed when _wasAway:
        _wasAway = false;
        _startWeather();
        _playEntrance();
      case _:
    }
  }

  void _playEntrance() {
    if (ref.read(motionEffectsProvider).entrance) {
      _entrance.forward(from: 0);
    } else {
      _entrance.value = 1;
    }
  }

  LayoutState? get _savedLayout => ref.read(appsProvider).value?.layout;

  LayoutState? get _layout => _move?.layout ?? _savedLayout;

  void _setPos(HomePos pos) {
    _pos = pos;
    if (pos is DockPos) _lastDock = pos.index;
  }

  /// Keeps the highlight on the same app when the list or layout changes (see [GridNavigation.relocate]).
  void _onAppsChanged(AsyncValue<AppsSnapshot>? previous, AsyncValue<AppsSnapshot> next) {
    final after = next.value?.layout;
    if (after == null || _move != null) return;
    final before = previous?.value?.layout;
    final pos = _pos;
    if (!_enteredOnce) {
      _enteredOnce = true;
      _playEntrance();
    }
    setState(
      () => _setPos(
        pos == null || before == null ? GridNavigation.start(after) : GridNavigation.relocate(pos, before, after),
      ),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final direction = _arrows[key];
    if (direction != null) {
      if (event is KeyUpEvent) {
        if (_held) setState(() => _held = false);
      } else {
        _onArrow(direction, held: event is KeyRepeatEvent);
      }
    } else if (LongPressDetector.isOk(key)) {
      return _okKey.handle(event);
    } else if (event is KeyDownEvent && key == LogicalKeyboardKey.contextMenu) {
      _openOptions();
    } else if (event is KeyDownEvent && (key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape)) {
      _onBack();
    } else if (key != LogicalKeyboardKey.goBack && key != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    // Back is always swallowed: a launcher never closes itself.
    return KeyEventResult.handled;
  }

  void _onArrow(NavDirection direction, {required bool held}) {
    final layout = _layout;
    final pos = _pos;
    if (layout == null || pos == null) {
      if (ref.read(appsProvider).hasError) _moveRetryFocus(direction);
      return;
    }
    final move = _move;
    if (move != null) {
      final result = move.move(direction);
      if (result == MoveResult.dockFull) _toast.show('Dock is full');
      setState(() {
        _held = held;
        _setPos(move.position);
      });
      return;
    }
    final next = GridNavigation.next(pos, direction, dockCount: layout.dock.length, gridCount: layout.order.length);
    if (next == null && !held) return;
    setState(() {
      _held = held;
      if (next != null) _setPos(next);
    });
  }

  /// When the app list failed, the screen has two stops: the "try again" message and the gear below it.
  void _moveRetryFocus(NavDirection direction) {
    if (direction == NavDirection.down && _retryFocused) setState(() => _retryFocused = false);
    if (direction == NavDirection.up && !_retryFocused) setState(() => _retryFocused = true);
  }

  AppEntry? _appAt(HomePos? pos) {
    final snapshot = ref.read(appsProvider).value;
    final layout = _layout;
    if (snapshot == null || layout == null) return null;
    final package = switch (pos) {
      DockPos(:final index) when index < layout.dock.length => layout.dock[index],
      GridPos(:final index) when index < layout.order.length => layout.order[index],
      _ => null,
    };
    return package == null ? null : snapshot.apps[package];
  }

  /// OK pressed and released.
  void _activate() {
    if (_move != null) return _drop();
    final apps = ref.read(appsProvider);
    if (apps.hasError) {
      if (_retryFocused) return ref.read(appsProvider.notifier).retry();
      return _openSettings();
    }
    final pos = _pos;
    if (pos is ClockPos) return _openSettings();
    if (pos is TvSettingsPos) {
      unawaited(_trySystemSettings(pos));
      return;
    }
    final app = _appAt(pos);
    if (app != null) {
      unawaited(_launch(app));
    } else if (pos is DockPos) {
      _openSettings();
    }
  }

  Future<void> _trySystemSettings(TvSettingsPos pos) async {
    if (!await ref.read(launcherChannelProvider).openSystemSettings()) {
      _toast.show('Not available on this TV');
    }
  }

  Future<void> _launch(AppEntry app) async {
    if (!await ref.read(appsRepositoryProvider).launch(app.packageName)) {
      _toast.show("Couldn't open ${app.label}");
    }
  }

  /// Long-press OK or the Menu key.
  void _openOptions() {
    if (_move != null) return _drop();
    final pos = _pos;
    if (pos is ClockPos) return _openSettings();
    final app = _appAt(pos);
    final layout = _savedLayout;
    if (app == null || layout == null) return; // the gear has no options menu
    unawaited(_runOptions(app, layout));
  }

  Future<void> _runOptions(AppEntry app, LayoutState layout) async {
    final option = await showAppOptions(
      context,
      app: app,
      inDock: layout.dock.contains(app.packageName),
      dockFull: layout.isDockFull,
    );
    if (!mounted || option == null) return;
    final apps = ref.read(appsProvider.notifier);
    final repository = ref.read(appsRepositoryProvider);
    switch (option) {
      case AppOption.move:
        final current = _savedLayout;
        if (current != null) setState(() => _move = MoveModeController(app.packageName, current));
      case AppOption.addToFavourites:
        apps.pin(app.packageName);
      case AppOption.removeFromFavourites:
        apps.unpin(app.packageName);
      case AppOption.hide:
        apps.hide(app.packageName);
        _toast.show('${app.label} hidden. Unhide it in Settings.');
      case AppOption.appInfo:
        if (!await repository.openAppInfo(app.packageName)) _toast.show('Not available on this TV');
      case AppOption.uninstall:
        await repository.requestUninstall(app.packageName);
    }
  }

  /// Ends Move mode and saves the new order; the highlight stays on the moved app.
  void _drop() {
    final move = _move;
    if (move == null) return;
    ref.read(appsProvider.notifier).setLayout(move.layout);
    final saved = _savedLayout;
    setState(() {
      _move = null;
      if (saved != null) _setPos(GridNavigation.positionOf(move.package, saved) ?? GridNavigation.start(saved));
    });
  }

  void _onBack() {
    if (_move != null) return _drop();
    final pos = _pos;
    final layout = _layout;
    if (layout == null) return;
    if (pos is GridPos) setState(() => _setPos(GridNavigation.toDock(pos, layout.dock.length)));
    if (pos is ClockPos) setState(() => _setPos(DockPos(pos.returnDock)));
    if (pos is TvSettingsPos) setState(() => _setPos(DockPos(pos.returnDock)));
  }

  void _openSettings() {
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())));
  }

  /// Home while HomeDeck is in front: drop a lifted tile, close menus and Settings, close the grid and
  /// highlight the dock tile that was highlighted last.
  void _onHomePressed() {
    if (!mounted) return;
    _okKey.cancel();
    _drop();
    Navigator.of(context).popUntil((route) => route.isFirst);
    final layout = _layout;
    if (layout != null) setState(() => _setPos(DockPos(math.min(_lastDock, layout.dock.length))));
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final apps = ref.watch(appsProvider);
    final effects = ref.watch(motionEffectsProvider);
    final snapshot = apps.value;
    final layout = _move?.layout ?? snapshot?.layout;
    final pos = _pos;

    return PopScope(
      canPop: false,
      child: Material(
        color: HdTokens.background,
        child: Focus(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _onKey,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Held still while the grid is open (it sits under the grid's dark overlay).
              HomeBackground(paused: pos is GridPos),
              if (snapshot != null && layout != null && pos != null)
                HomeContent(
                  snapshot: snapshot,
                  layout: layout,
                  pos: pos,
                  move: _move,
                  instant: _held,
                  effects: effects,
                  entrance: _entrance,
                  dockScroll: _dockScroll,
                  gridScroll: _gridScroll,
                  scrolls: _scrolls,
                )
              else
                EmptyContent(failed: apps.hasError, retryFocused: _retryFocused),
              if (_move != null)
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: HdTokens.marginV,
                  child: Center(child: HdPill(text: 'Use the arrows to move. Press OK or Back to drop.')),
                ),
              HdToast(controller: _toast, bottom: _move != null ? HdTokens.marginV + 86 : HdTokens.marginV * 2),
            ],
          ),
        ),
      ),
    );
  }
}
