import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/app_entry.dart';
import '../domain/device_type.dart';

/// Typed Dart API over MethodChannel `homedeck/launcher` (design/technical/platform-channel.md).
/// Kotlin never throws across the channel; any [PlatformException] or missing plugin here is a second
/// safety net and turns into the same empty answer.
class LauncherChannel {
  LauncherChannel([MethodChannel? channel]) : _channel = channel ?? const MethodChannel('homedeck/launcher') {
    _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;
  final _homePressed = StreamController<void>.broadcast();

  /// Fires when Home is pressed while HomeDeck is already in front, and on Fire TV whenever the Home
  /// catcher brings HomeDeck back.
  Stream<void> get homePressed => _homePressed.stream;

  /// Launchable apps, or null when the list could not be read at all.
  Future<List<AppEntry>?> listApps() async {
    final raw = await _call<List<Object?>>('listApps');
    if (raw == null) return null;
    return [
      for (final item in raw)
        if (item is Map) ?AppEntry.fromMap(item),
    ];
  }

  Future<Uint8List?> loadBanner(String package) => _call<Uint8List>('loadBanner', {'package': package});

  Future<Uint8List?> loadIcon(String package) => _call<Uint8List>('loadIcon', {'package': package});

  Future<bool> launchApp(String package) => _flag('launchApp', {'package': package});

  Future<bool> openAppInfo(String package) => _flag('openAppInfo', {'package': package});

  Future<bool> requestUninstall(String package) => _flag('requestUninstall', {'package': package});

  Future<bool> isDefaultHome() => _flag('isDefaultHome');

  Future<DeviceType> deviceType() async => DeviceType.fromChannel(await _call<String>('deviceType'));

  /// Asks for permission to read pictures (only when the storage picker opens). True if granted.
  Future<bool> requestImagePermission() => _flag('requestImagePermission');

  /// Pictures in the TV's Pictures and Download folders, newest first (at most 500).
  Future<List<StorageImage>> listImages() async {
    final raw = await _call<List<Object?>>('listImages');
    return [
      for (final item in raw ?? const [])
        if (item is Map) ?StorageImage.fromMap(item),
    ];
  }

  /// A picture decoded and shrunk to fit [maxWidth] x [maxHeight], as JPEG bytes; null if unreadable.
  Future<Uint8List?> readImage(String uri, {required int maxWidth, required int maxHeight}) =>
      _call<Uint8List>('readImage', {'uri': uri, 'maxWidth': maxWidth, 'maxHeight': maxHeight});

  /// Fire TV: opens Amazon's home screen and pauses the Home catcher for 2 minutes.
  Future<bool> openAmazonHome() => _flag('openAmazonHome');

  Future<CatcherStatus> catcherStatus() async => CatcherStatus.fromChannel(await _call<String>('catcherStatus'));

  Future<void> setCatcherEnabled(bool enabled) => _call<void>('setCatcherEnabled', {'enabled': enabled});

  Future<ScreensaverStatus> screensaverStatus() async =>
      ScreensaverStatus.fromMap(await _call<Map<Object?, Object?>>('screensaverStatus'));

  /// Turns the HomeDeck clock screensaver on or off. [previous] is the component to put back when off.
  Future<ScreensaverSwitch> setScreensaverEnabled(bool enabled, {String? previous}) async => ScreensaverSwitch.fromMap(
    await _call<Map<Object?, Object?>>('setScreensaverEnabled', {'enabled': enabled, 'previous': previous}),
  );

  Future<bool> openSystemSettings() => _flag('openSystemSettings');

  Future<bool> _flag(String method, [Map<String, Object?>? args]) async => await _call<bool>(method, args) ?? false;

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      debugPrint('LauncherChannel.$method failed: ${e.message}');
    } on MissingPluginException {
      debugPrint('LauncherChannel.$method: no platform side');
    }
    return null;
  }

  Future<void> _onCall(MethodCall call) async {
    if (call.method == 'homePressed') _homePressed.add(null);
  }
}

/// One picture found by `listImages`.
class StorageImage {
  const StorageImage({required this.uri, required this.name, required this.dateTaken});

  final String uri;
  final String name;
  final DateTime dateTaken;

  static StorageImage? fromMap(Map<Object?, Object?> map) {
    final uri = map['uri'];
    if (uri is! String || uri.isEmpty) return null;
    final name = map['name'];
    final date = map['dateTaken'];
    return StorageImage(
      uri: uri,
      name: name is String ? name : '',
      dateTaken: DateTime.fromMillisecondsSinceEpoch(date is num ? date.toInt() : 0),
    );
  }
}

/// Fire TV Home catcher state, from `catcherStatus`.
enum CatcherStatus {
  notSetUp,
  on,
  off;

  static CatcherStatus fromChannel(Object? value) => switch (value) {
    'on' => on,
    'off' => off,
    _ => notSetUp,
  };
}

/// Shield screensaver state, from `screensaverStatus`.
class ScreensaverStatus {
  const ScreensaverStatus({this.componentEnabled = false, this.isActive = false, this.canSwitch = false});

  /// HomeDeck Clock is in the system screensaver list.
  final bool componentEnabled;

  /// The system screensaver is HomeDeck Clock.
  final bool isActive;

  /// HomeDeck may switch the screensaver itself (setup-shield.ps1 granted the permission).
  final bool canSwitch;

  static ScreensaverStatus fromMap(Map<Object?, Object?>? map) => ScreensaverStatus(
    componentEnabled: map?['componentEnabled'] == true,
    isActive: map?['isActive'] == true,
    canSwitch: map?['canSwitch'] == true,
  );
}

/// [noSettingsPage]: the TV's screensaver list was needed but this TV has none HomeDeck can open.
enum ScreensaverSwitchMode { switched, openedSettings, unsupported, noSettingsPage }

/// Result of `setScreensaverEnabled`. [previous] is set only when turning on switched directly.
class ScreensaverSwitch {
  const ScreensaverSwitch(this.mode, {this.previous});

  final ScreensaverSwitchMode mode;
  final String? previous;

  static ScreensaverSwitch fromMap(Map<Object?, Object?>? map) {
    final mode = switch (map?['mode']) {
      'switched' => ScreensaverSwitchMode.switched,
      'openedSettings' => ScreensaverSwitchMode.openedSettings,
      'noSettingsPage' => ScreensaverSwitchMode.noSettingsPage,
      _ => ScreensaverSwitchMode.unsupported,
    };
    final previous = map?['previous'];
    return ScreensaverSwitch(mode, previous: previous is String && previous.isNotEmpty ? previous : null);
  }
}
