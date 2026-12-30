import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/device_type.dart';
import 'package:homedeck/domain/motion_effects.dart';

void main() {
  const pune = GeoPlace(name: 'Pune, Maharashtra, India', lat: 18.52, lon: 73.86);

  group('AppSettings', () {
    test('defaults match the design', () {
      const s = AppSettings();
      expect(s.firstRunDone, isFalse);
      expect(s.wallpaper, const BuiltInWallpaper('gradient-1'));
      expect(s.dim, 40);
      expect(s.weatherOn, isFalse);
      expect(s.units, TempUnits.c);
      expect(s.showDate, isTrue);
      expect(s.screensaverEnabled, isFalse);
      expect(s.screensaverBackground, ScreensaverBackground.sky);
      expect(s.motion, isNull);
    });

    test('round-trips through JSON', () {
      final s = const AppSettings()
          .withCity(pune)
          .copyWith(
            firstRunDone: true,
            wallpaper: const FileWallpaper('wallpaper.jpg', revision: 3),
            dim: 60,
            units: TempUnits.f,
            showDate: false,
            screensaverEnabled: true,
            screensaverBackground: ScreensaverBackground.solid,
            previousScreensaverComponent: 'com.google/.Backdrop',
            motion: MotionMode.reduced,
          );
      expect(AppSettings.fromJson(s.toJson()), s);
    });

    test('a newer schema gives null; wrong types take defaults', () {
      expect(AppSettings.fromJson({'schema': 2}), isNull);
      expect(AppSettings.fromJson({'schema': 'x'}), isNull);
      final s = AppSettings.fromJson({'schema': 1, 'dim': 'dark', 'showDate': 3, 'units': 'k', 'unknown': true})!;
      expect(s, const AppSettings());
    });

    test('an old file with catcherEnabled still loads (the catcher state lives on the Android side)', () {
      final s = AppSettings.fromJson({'schema': 1, 'catcherEnabled': false, 'dim': 20})!;
      expect(s, const AppSettings().copyWith(dim: 20));
      expect(s.toJson().containsKey('catcherEnabled'), isFalse);
    });

    test('screensaver background: 1.2.0 black reads as Solid; wallpaper, missing or unknown as the sky', () {
      ScreensaverBackground read(Map<String, Object?> extra) =>
          AppSettings.fromJson({'schema': 1, ...extra})!.screensaverBackground;
      expect(read({'screensaverBackground': 'sky'}), ScreensaverBackground.sky);
      expect(read({'screensaverBackground': 'solid'}), ScreensaverBackground.solid);
      expect(read({'screensaverBackground': 'black'}), ScreensaverBackground.solid);
      expect(read({'screensaverBackground': 'wallpaper'}), ScreensaverBackground.sky);
      expect(read({}), ScreensaverBackground.sky);
      expect(read({'screensaverBackground': 'neon'}), ScreensaverBackground.sky);
      // The pre-1.2.0 wallpaper switch is no longer read.
      expect(read({'screensaverUseWallpaper': true}), ScreensaverBackground.sky);
      final json = const AppSettings(screensaverBackground: ScreensaverBackground.solid).toJson();
      expect(json['screensaverBackground'], 'solid');
      expect(json.containsKey('screensaverUseWallpaper'), isFalse);
    });

    test('screensaver choice: off is Device default; on is Animation or Solid background; OK cycles all three', () {
      ScreensaverChoice of(Map<String, Object?> extra) =>
          ScreensaverChoice.of(AppSettings.fromJson({'schema': 1, ...extra})!);
      expect(of({}), ScreensaverChoice.deviceDefault);
      expect(of({'screensaverBackground': 'black'}), ScreensaverChoice.deviceDefault);
      expect(of({'screensaverEnabled': true}), ScreensaverChoice.animation);
      expect(of({'screensaverEnabled': true, 'screensaverBackground': 'sky'}), ScreensaverChoice.animation);
      expect(of({'screensaverEnabled': true, 'screensaverBackground': 'black'}), ScreensaverChoice.solid);
      expect(of({'screensaverEnabled': true, 'screensaverBackground': 'wallpaper'}), ScreensaverChoice.animation);
      expect(ScreensaverChoice.animation.next, ScreensaverChoice.solid);
      expect(ScreensaverChoice.solid.next, ScreensaverChoice.deviceDefault);
      expect(ScreensaverChoice.deviceDefault.next, ScreensaverChoice.animation);
      expect(ScreensaverChoice.deviceDefault.background, isNull);
    });

    test('dim is clamped to 0-80 in steps of 10', () {
      expect(const AppSettings().copyWith(dim: 95).dim, 80);
      expect(const AppSettings().copyWith(dim: -10).dim, 0);
      expect(AppSettings.fromJson({'schema': 1, 'dim': 47})!.dim, 40);
    });

    test('weather is on only with a whole city', () {
      expect(AppSettings.fromJson({'schema': 1, 'weatherOn': true, 'weatherCity': 'Pune'})!.showWeather, isFalse);
      final withCity = const AppSettings().withCity(pune);
      expect(withCity.weatherOn, isTrue);
      expect(withCity.showWeather, isTrue);
      expect(withCity.copyWith(weatherOn: false).showWeather, isFalse);
    });

    test('copyWith can clear the previous screensaver and the motion choice', () {
      final s = const AppSettings().copyWith(previousScreensaverComponent: 'a/.B', motion: MotionMode.full);
      final cleared = s.copyWith(previousScreensaverComponent: null, motion: null);
      expect(cleared.previousScreensaverComponent, isNull);
      expect(cleared.motion, isNull);
      expect(s.copyWith(dim: 10).previousScreensaverComponent, 'a/.B');
    });
  });

  group('MotionEffects', () {
    test('default is Full on every TV', () {
      expect(MotionEffects.defaultMode(DeviceType.fireTv), MotionMode.full);
      expect(MotionEffects.defaultMode(DeviceType.shield), MotionMode.full);
      expect(MotionEffects.defaultMode(DeviceType.other), MotionMode.full);
    });

    test('the user choice wins; an unknown TV is Reduced until known', () {
      expect(MotionEffects.modeFor(MotionMode.full, DeviceType.fireTv), MotionMode.full);
      expect(MotionEffects.modeFor(MotionMode.reduced, DeviceType.shield), MotionMode.reduced);
      expect(MotionEffects.modeFor(null, null), MotionMode.reduced);
      expect(MotionEffects.modeFor(null, DeviceType.shield), MotionMode.full);
    });

    test('Reduced switches every extra effect off; Full switches them on', () {
      final reduced = MotionEffects.of(MotionMode.reduced);
      expect([reduced.glide, reduced.sheen, reduced.entrance, reduced.clockFade], everyElement(isFalse));
      final full = MotionEffects.of(MotionMode.full);
      expect([full.glide, full.sheen, full.entrance, full.clockFade], everyElement(isTrue));
    });
  });
}
