import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../data/settings_providers.dart';
import '../../../domain/app_settings.dart';
import '../../../domain/device_type.dart';
import '../../../domain/sky_scene.dart';
import '../sky/sky_painter.dart';
import '../sky/sky_specs.dart';
import '../sky/weather_sky.dart';
import 'christmas_assets.dart';
import 'christmas_painter.dart';

/// Christmas Wonderland: the home screen's background in December and January (Settings → Theme). Same inputs and
/// rules as [WeatherSky]: the weather and time of day from [weatherProvider] and the clock, Full motion
/// or a still frame, the light tier on Fire TV, held still while the grid is open.
class ChristmasSky extends ConsumerWidget {
  const ChristmasSky({super.key, this.paused = false});

  final bool paused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showWeather = ref.watch(settingsProvider.select((s) => s.showWeather));
    final reading = showWeather ? ref.watch(weatherProvider.select((w) => w.reading)) : null;
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final device = ref.watch(deviceProvider).value;
    final motion = ref.watch(motionModeProvider) == MotionMode.full && !MediaQuery.disableAnimationsOf(context);
    final scene = SkyScene.of(reading, now);
    return ChristmasView(
      // The moon's phase does not show in the Christmas pictures, so it does not reload the scene.
      scene: SkyScene(kind: scene.kind, time: scene.time, rainAmount: scene.rainAmount),
      animate: motion,
      paused: paused,
      tier: device == null ? null : (device == DeviceType.fireTv ? SkyTier.light : SkyTier.full),
    );
  }
}

/// Visual part of [ChristmasSky], free of providers so it can be previewed and tested. Works like
/// [SkyView]:
/// - **Loading:** the shared pictures once per app run, then each scene [SkyView.bakeDelay] after its
///   last change (the old scene stays until the new one is ready). Nothing loads while Home is covered
///   or in the background, or while the TV type is unknown (plain sky gradient).
/// - **Motion:** a periodic [Timer] at [SkyView.fpsOf] (30 fps, light tier 15) repaints only the sky.
///   Stopped while covered and in the background; still frame when not animating, paused or too slow.
/// - **Cross-fade:** a new scene fades in over 2 s from a snapshot of the old one.
/// - **Memory:** the scene's picture and clouds are freed in the background and loaded again on return.
/// - **Slow frames:** 20 of 60 frames over [SkyView.slowFrameOf] → light tier (colour layers baked into
///   the picture, half the particles, the nearest clouds only); again → still. Cleared when Home comes back or is uncovered.
class ChristmasView extends StatefulWidget {
  const ChristmasView({
    super.key,
    required this.scene,
    this.animate = true,
    this.paused = false,
    this.tier = SkyTier.full,
    this.shade = true,
    this.fullScreen = false,
  });

  /// The Shield screensaver: the village fills the screen ([ChristmasPainter.fullScreen]).
  final bool fullScreen;

  final SkyScene scene;
  final bool animate;
  final bool paused;
  final SkyTier? tier;
  final bool shade;

  @override
  State<ChristmasView> createState() => ChristmasViewState();
}

@visibleForTesting
class ChristmasViewState extends State<ChristmasView> {
  final _time = ValueNotifier<double>(SkyGeometry.stillTime);
  late final AppLifecycleListener _lifecycle;
  Timer? _stepTimer;
  int _stepFps = 0;
  double _base = SkyGeometry.stillTime;
  bool _inFront = true;
  bool _covered = false;

  ChristmasSprites? _sprites;
  ChristmasAssets? _assets;
  Timer? _loadTimer;
  (SkyScene, SkyTier)? _loading;
  int _generation = 0;
  ui.Image? _fadeFrom;
  double _fadeStart = 0;

  int _stepDown = 0;
  int _checked = 0;
  int _slow = 0;
  int _warmUp = 0;

  bool get animating => _stepTimer != null;
  ChristmasAssets? get assets => _assets;
  bool get loading => _loadTimer != null || _loading != null;

  SkyTier? get _tier {
    final asked = widget.tier;
    if (asked == null) return null;
    return _stepDown >= 1 ? SkyTier.light : asked;
  }

  bool get _still => !widget.animate || _stepDown >= 2;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    SchedulerBinding.instance.addTimingsCallback(onTimings);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final covered = !TickerMode.valuesOf(context).enabled;
    if (_covered && !covered) _recover();
    _covered = covered;
    _covered ? _cancelLoad() : _want();
    _sync();
  }

  @override
  void didUpdateWidget(ChristmasView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _want();
    _sync();
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(onTimings);
    _lifecycle.dispose();
    _cancelLoad();
    _stopSteps();
    _endFade();
    _assets?.dispose();
    _time.dispose();
    super.dispose();
  }

  void _onLifecycle(AppLifecycleState state) {
    final inFront = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (inFront == _inFront) return;
    _inFront = inFront;
    if (!inFront) {
      _cancelLoad();
      _endFade();
      final old = _assets;
      _assets = null;
      _sync();
      if (mounted) setState(() {});
      old?.dispose();
    } else {
      _recover();
      _want();
    }
  }

  void _recover() {
    _stepDown = 0;
    _checked = 0;
    _slow = 0;
    _warmUp = SkyView.warmUpFramesOf(widget.tier);
  }

  void _sync() {
    final run = !_still && !widget.paused && _inFront && !_covered && _assets != null && _sprites != null;
    final fps = SkyView.fpsOf(_assets?.tier ?? _tier);
    if (run && (_stepTimer == null || _stepFps != fps)) {
      _stopSteps();
      _stepFps = fps;
      _stepTimer = Timer.periodic(Duration(microseconds: Duration.microsecondsPerSecond ~/ fps), _onStep);
    } else if (!run) {
      _stopSteps();
    }
    if (_still) {
      _endFade();
      _base = SkyGeometry.stillTime;
      _time.value = SkyGeometry.stillTime;
    }
  }

  void _stopSteps() {
    final timer = _stepTimer;
    if (timer == null) return;
    timer.cancel();
    _stepTimer = null;
    _base = _time.value;
  }

  void _onStep(Timer timer) {
    _time.value = _base + timer.tick / _stepFps;
    if (_fadeFrom != null && _time.value - _fadeStart >= SkyPainter.fadeSeconds) setState(_endFade);
  }

  // ---------- loading ----------

  void _want() {
    final tier = _tier;
    final shown = _assets;
    if (shown != null && shown.scene == widget.scene && shown.tier == tier) return _cancelLoad();
    if (tier == null || _covered || !_inFront) return _cancelLoad();
    if (_loading == (widget.scene, tier)) return;
    _cancelLoad();
    _loading = (widget.scene, tier);
    _loadTimer = Timer(SkyView.bakeDelay, _load);
  }

  Future<void> _load() async {
    _loadTimer = null;
    final wanted = _loading;
    if (wanted == null) return;
    final generation = ++_generation;
    final (scene, tier) = wanted;
    try {
      final sprites = _sprites ?? await ChristmasSprites.load();
      if (!mounted || generation != _generation) return;
      _sprites = sprites;
      final next = await ChristmasAssets.load(scene, tier);
      if (!mounted || generation != _generation) return next.dispose();
      _loading = null;
      _install(next);
    } catch (e) {
      // A missing or damaged picture: keep what is on screen (or the plain sky) and say so in the log.
      debugPrint('HomeDeck christmas: could not load ${scene.kind.name}/${scene.time.name}: $e');
      if (generation == _generation) _loading = null;
    }
  }

  void _cancelLoad() {
    _loadTimer?.cancel();
    _loadTimer = null;
    _loading = null;
    _generation++;
  }

  void _install(ChristmasAssets next) {
    final old = _assets;
    if (!_still && !widget.paused && old != null) {
      final recorder = ui.PictureRecorder();
      const size = Size(SkyGeometry.width, SkyGeometry.height);
      ChristmasPainter(
        assets: old,
        sprites: _sprites,
        scene: old.scene,
        time: _time,
        fadeFrom: _fadeFrom,
        fadeStart: _fadeStart,
        fullScreen: widget.fullScreen,
      ).paint(Canvas(recorder), size);
      final picture = recorder.endRecording();
      final snapshot = picture.toImageSync(size.width.toInt(), size.height.toInt());
      picture.dispose();
      _endFade();
      _fadeFrom = snapshot;
      _fadeStart = _time.value;
    } else {
      _endFade();
    }
    old?.dispose();
    setState(() => _assets = next);
    _checked = 0;
    _slow = 0;
    _warmUp = SkyView.warmUpFramesOf(next.tier);
    _sync();
    debugPrint(
      'HomeDeck christmas: ready tier=${next.tier.name} ${next.scene.kind.name}/${next.scene.time.name}, '
      '${animating ? 'moving at ${SkyView.fpsOf(next.tier)} fps' : 'still'}',
    );
  }

  void _endFade() {
    _fadeFrom?.dispose();
    _fadeFrom = null;
  }

  // ---------- slow frames ----------

  @visibleForTesting
  void onTimings(List<ui.FrameTiming> timings) {
    if (!animating || _stepDown >= 2 || loading) return;
    final slow = SkyView.slowFrameOf(_assets?.tier);
    for (final t in timings) {
      if (_warmUp > 0) {
        _warmUp--;
        continue;
      }
      _checked++;
      if (t.rasterDuration > slow) _slow++;
    }
    if (_checked < SkyView.framesChecked) return;
    final tooSlow = _slow >= SkyView.slowFramesToStepDown;
    _checked = 0;
    _slow = 0;
    if (!tooSlow || !mounted) return;
    final next = _tier == SkyTier.full ? 1 : 2;
    debugPrint('HomeDeck christmas: frames too slow, step down → ${next == 1 ? 'light' : 'still'}');
    setState(() => _stepDown = next);
    _want();
    _sync();
  }

  @override
  Widget build(BuildContext context) {
    final assets = _assets;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: ChristmasPainter(
              assets: _sprites == null ? null : assets,
              sprites: _sprites,
              scene: assets?.scene ?? widget.scene,
              time: _time,
              fadeFrom: _fadeFrom,
              fadeStart: _fadeStart,
              fullScreen: widget.fullScreen,
            ),
          ),
        ),
        if (widget.shade) const RepaintBoundary(child: CustomPaint(painter: SkyShadePainter())),
      ],
    );
  }
}
