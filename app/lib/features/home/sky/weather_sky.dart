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
import 'sky_assets.dart';
import 'sky_baker.dart';
import 'sky_painter.dart';
import 'sky_specs.dart';

/// The home screen's background: the weather sky for the current weather and time of day, with its
/// fixed shade on top. Picks the scene from [weatherProvider] (when weather is on) and the clock.
/// [paused] (the grid is open, the sky is under its dark overlay) holds the current frame.
class WeatherSky extends ConsumerWidget {
  const WeatherSky({super.key, this.paused = false});

  final bool paused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showWeather = ref.watch(settingsProvider.select((s) => s.showWeather));
    final reading = showWeather ? ref.watch(weatherProvider.select((w) => w.reading)) : null;
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final device = ref.watch(deviceProvider).value;
    final motion = ref.watch(motionModeProvider) == MotionMode.full && !MediaQuery.disableAnimationsOf(context);
    return SkyView(
      scene: SkyScene.of(reading, now),
      animate: motion,
      paused: paused,
      // Light on Fire TV. While the TV type is unknown nothing is baked yet (plain sky), so the Shield
      // does not bake twice.
      tier: device == null ? null : (device == DeviceType.fireTv ? SkyTier.light : SkyTier.full),
    );
  }
}

/// Visual part of [WeatherSky], free of providers so it can be previewed and tested.
///
/// - **Baking:** a scene change is baked [bakeDelay] after the last change (so not during the Home
///   entrance), one piece per frame ([SkyBakeJob]); the old scene stays on screen until the new one is
///   ready. Nothing is baked while Home is covered or in the background; that waits until it shows.
///   With [tier] null (TV type unknown) nothing is baked and the plain sky gradient shows.
/// - **Motion:** one periodic [Timer] moves the time on in 1/[fpsOf] s steps and the sky repaints only
///   then: 30 frames a second (light tier: 15), not one per vsync. Stopped while another screen covers
///   Home ([TickerMode] off) and in the background. Not animating ([animate] false, [paused], or frames
///   too slow even on the light tier): a still frame.
/// - **Cross-fade:** a new scene fades in over 2 s over a snapshot of the previous frame; the old
///   scene's images are freed straight after the snapshot. Not animating: swapped at once.
/// - **Memory:** the scene's images are freed when HomeDeck goes to the background and rebaked on
///   return.
/// - **Slow frames:** 20 of 60 frames with raster time over [slowFrameOf] (full 12 ms, light 40 ms)
///   → light tier; again on light → still. Not counted: frames while a bake runs and the first
///   [warmUpSeconds] of frames after a new scene shows, Home comes back to the front or is uncovered.
///   Coming back or being uncovered also clears any step down, so one slow spell (e.g. waking from the
///   screensaver) never freezes Home for good. Frame times are logged (`HomeDeck sky:`) now and then,
///   and once per bake.
class SkyView extends StatefulWidget {
  const SkyView({
    super.key,
    required this.scene,
    this.animate = true,
    this.paused = false,
    this.tier = SkyTier.full,
    this.shade = true,
  });

  final SkyScene scene;
  final bool animate;
  final bool paused;
  final SkyTier? tier;

  /// The home screen's fixed lower shade ([SkyShadePainter]); off in the Shield screensaver.
  final bool shade;

  /// The sky repaints at 30 fps (light tier 15, Fire TV); focus animations keep their 60.
  static int fpsOf(SkyTier? tier) => tier == SkyTier.light ? 15 : 30;

  /// Quiet time before a bake starts (also covers the 420 ms Home entrance).
  static const bakeDelay = Duration(seconds: 1);

  /// A frame slower than this counts as slow: 12 ms on the full tier (33 ms per step), 40 ms on the light
  /// one (66 ms per step at 15 fps; the Fire TV 4K Max draws a light frame in about 23 ms).
  static Duration slowFrameOf(SkyTier? tier) => Duration(milliseconds: tier == SkyTier.light ? 40 : 12);

  /// Frames not checked after a new scene shows, Home comes back to the front or is uncovered.
  static const warmUpSeconds = 2;
  static int warmUpFramesOf(SkyTier? tier) => fpsOf(tier) * warmUpSeconds;

  /// Frame times are logged every this many checked windows (and after a bake, and on a step down).
  static const logEvery = 10;
  static const framesChecked = 60;
  static const slowFramesToStepDown = 20;

  @override
  State<SkyView> createState() => SkyViewState();
}

@visibleForTesting
class SkyViewState extends State<SkyView> {
  Timer? _stepTimer;
  int _stepFps = 0;
  final _time = ValueNotifier<double>(SkyGeometry.stillTime);
  late final AppLifecycleListener _lifecycle;
  double _base = SkyGeometry.stillTime;
  bool _inFront = true;
  bool _covered = false;

  /// 0 = as asked, 1 = light tier, 2 = still frame (slow frames).
  int _stepDown = 0;
  int _checked = 0;
  int _slowCount = 0;
  int _window = 0;
  int _warmUp = 0;
  int _rasterSum = 0;
  int _rasterMax = 0;
  int _buildSum = 0;
  int _firstVsync = -1;
  int _lastVsync = 0;

  SkyAssets? _assets;
  SkyBakeJob? _job;
  Timer? _bakeTimer;
  Stopwatch? _bakeClock;
  (SkyScene, SkyTier)? _timerFor;
  int? _frameCallback;
  ui.Image? _fadeFrom;
  double _fadeStart = 0;

  /// True while the sky moves (its step timer runs: baked, in front, not covered, not still).
  bool get animating => _stepTimer != null;

  /// Frames still to be skipped by the slow-frame check (warm-up).
  @visibleForTesting
  int get warmUpLeft => _warmUp;

  /// The scene's images, null until baked (and while HomeDeck is in the background).
  SkyAssets? get assets => _assets;

  /// A bake is waiting for its delay or running piece by piece.
  bool get baking => _bakeTimer != null || _job != null;

  SkyTier? get _tier {
    final asked = widget.tier;
    if (asked == null) return null;
    return _stepDown >= 1 ? SkyTier.light : asked;
  }

  bool get _still => !widget.animate || _stepDown >= 2;

  /// The tier on screen (the asked one until its assets are baked).
  SkyTier? get _shownTier => _assets?.tier ?? _tier;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    SchedulerBinding.instance.addTimingsCallback(onTimings);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A screen on top of Home: the sky stops and a pending bake waits.
    final covered = !TickerMode.valuesOf(context).enabled;
    if (_covered && !covered) _recover('uncovered');
    _covered = covered;
    if (_covered) {
      _cancelBake();
    } else {
      _want();
    }
    _sync();
  }

  @override
  void didUpdateWidget(SkyView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _want();
    _sync();
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(onTimings);
    _lifecycle.dispose();
    _cancelBake();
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
      // Background (another app, screensaver): free the images; they are rebaked on return.
      _cancelBake();
      _endFade();
      final old = _assets;
      _assets = null;
      _sync();
      if (mounted) setState(() {});
      old?.dispose();
    } else {
      _recover('back in front');
      _want();
    }
  }

  /// Back in front or uncovered: forget earlier slow frames and any step down (rebaking at the asked
  /// tier), and skip the first frames while the TV settles.
  void _recover(String why) {
    if (_stepDown > 0) debugPrint('HomeDeck sky: $why, step down cleared');
    _stepDown = 0;
    _resetWindow();
    _warmUp = SkyView.warmUpFramesOf(widget.tier);
  }

  /// Starts, stops or freezes the step timer for the current state.
  void _sync() {
    final run = !_still && !widget.paused && _inFront && !_covered && _assets != null;
    final fps = SkyView.fpsOf(_shownTier);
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

  /// One step: the new time repaints the sky (its painter listens to [_time]), which asks for one frame.
  /// [Timer.tick] counts steps a busy moment skipped, so the sky keeps real time.
  void _onStep(Timer timer) {
    _time.value = _base + timer.tick / _stepFps;
    if (_fadeFrom != null && _time.value - _fadeStart >= SkyPainter.fadeSeconds) setState(_endFade);
  }

  // ---------- baking ----------

  /// Bakes the wanted scene unless it is already shown or on its way; waits while hidden or the TV
  /// type is unknown.
  void _want() {
    final tier = _tier;
    final shown = _assets;
    if (shown != null && shown.scene == widget.scene && shown.tier == tier) return _cancelBake();
    if (tier == null || _covered || !_inFront) return _cancelBake();
    final job = _job;
    if (job != null && job.scene == widget.scene && job.tier == tier) return;
    if (_bakeTimer != null && _timerFor == (widget.scene, tier)) return;
    _cancelBake();
    _timerFor = (widget.scene, tier);
    _bakeTimer = Timer(SkyView.bakeDelay, _startBake);
  }

  void _startBake() {
    _bakeTimer = null;
    final tier = _tier;
    if (tier == null) return;
    _job = SkyBakeJob(widget.scene, tier);
    _bakeClock = Stopwatch()..start();
    _nextPiece();
  }

  void _nextPiece() {
    _frameCallback = SchedulerBinding.instance.scheduleFrameCallback((_) {
      _frameCallback = null;
      final job = _job;
      if (job == null || !mounted) return;
      if (!job.step()) return _nextPiece();
      _job = null;
      _install(job.result!);
    });
  }

  void _cancelBake() {
    _bakeTimer?.cancel();
    _bakeTimer = null;
    final id = _frameCallback;
    if (id != null) SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    _frameCallback = null;
    _job?.cancel();
    _job = null;
  }

  /// Shows freshly baked assets: cross-fade from a snapshot of what is on screen (when moving), and
  /// free the old scene straight away.
  void _install(SkyAssets next) {
    final old = _assets;
    if (!_still && !widget.paused) {
      final recorder = ui.PictureRecorder();
      const size = Size(SkyGeometry.width, SkyGeometry.height);
      SkyPainter(
        assets: old,
        scene: widget.scene,
        time: _time,
        fadeFrom: _fadeFrom,
        fadeStart: _fadeStart,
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
    _resetWindow();
    _window = 0;
    _warmUp = SkyView.warmUpFramesOf(next.tier);
    _sync();
    debugPrint(
      'HomeDeck sky: baked tier=${next.tier.name} ${next.scene.kind.name}/${next.scene.time.name} '
      'in ${_bakeClock?.elapsedMilliseconds ?? '?'} ms, '
      '${animating ? 'moving at ${SkyView.fpsOf(next.tier)} fps' : 'still'}',
    );
  }

  void _endFade() {
    _fadeFrom?.dispose();
    _fadeFrom = null;
  }

  // ---------- slow frames ----------

  /// Counts slow frames while the sky moves; too many steps it down (light tier, then a still frame).
  /// Frames while a bake runs and the warm-up frames are skipped. Also sums the frame times for the log
  /// line.
  @visibleForTesting
  void onTimings(List<ui.FrameTiming> timings) {
    if (!animating || _stepDown >= 2 || _job != null) return;
    var checked = timings;
    if (_warmUp > 0) {
      final skip = _warmUp < timings.length ? _warmUp : timings.length;
      _warmUp -= skip;
      checked = timings.sublist(skip);
    }
    final slow = SkyView.slowFrameOf(_shownTier);
    for (final t in checked) {
      _checked++;
      final raster = t.rasterDuration;
      if (raster > slow) _slowCount++;
      _rasterSum += raster.inMicroseconds;
      if (raster.inMicroseconds > _rasterMax) _rasterMax = raster.inMicroseconds;
      _buildSum += t.buildDuration.inMicroseconds;
      final vsync = t.timestampInMicroseconds(ui.FramePhase.vsyncStart);
      if (_firstVsync < 0) _firstVsync = vsync;
      _lastVsync = vsync;
    }
    if (_checked < SkyView.framesChecked) return;
    final tooSlow = _slowCount >= SkyView.slowFramesToStepDown;
    final next = _tier == SkyTier.full ? 1 : 2;
    if (tooSlow || _window % SkyView.logEvery == 0) _log(tooSlow ? (next == 1 ? 'light' : 'still') : null);
    _window++;
    _resetWindow();
    if (!tooSlow || !mounted) return;
    setState(() => _stepDown = next);
    _want();
    _sync();
  }

  void _resetWindow() {
    _checked = 0;
    _slowCount = 0;
    _rasterSum = 0;
    _rasterMax = 0;
    _buildSum = 0;
    _firstVsync = -1;
  }

  /// One logcat line (tag `flutter`) about the last [SkyView.framesChecked] frames: the tier and its
  /// step rate, frames actually drawn per second, raster and build times, and any step down.
  void _log(String? stepDown) {
    String ms(num us) => (us / 1000).toStringAsFixed(1);
    final tier = _shownTier;
    final span = _lastVsync - _firstVsync;
    final drawn = span > 0 ? ((_checked - 1) * Duration.microsecondsPerSecond / span).toStringAsFixed(1) : '?';
    debugPrint(
      'HomeDeck sky: tier=${tier?.name} fps=${SkyView.fpsOf(tier)} drawn=$drawn/s '
      'raster avg=${ms(_rasterSum / _checked)} max=${ms(_rasterMax)} ms build avg=${ms(_buildSum / _checked)} ms '
      'slow=$_slowCount/$_checked${stepDown == null ? '' : ' step down → $stepDown'}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: SkyPainter(
              assets: _assets,
              scene: _assets?.scene ?? widget.scene,
              time: _time,
              fadeFrom: _fadeFrom,
              fadeStart: _fadeStart,
            ),
          ),
        ),
        if (widget.shade) const RepaintBoundary(child: CustomPaint(painter: SkyShadePainter())),
      ],
    );
  }
}
