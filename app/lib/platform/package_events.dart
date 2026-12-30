import 'package:flutter/services.dart';

enum PackageEventKind { added, removed, replaced }

/// An app was installed, uninstalled or updated.
class PackageEvent {
  const PackageEvent(this.kind, this.package);

  final PackageEventKind kind;
  final String package;
}

/// Stream over EventChannel `homedeck/packages`. Malformed events are skipped.
class PackageEvents {
  PackageEvents([EventChannel? channel]) : _channel = channel ?? const EventChannel('homedeck/packages');

  final EventChannel _channel;

  Stream<PackageEvent> get stream => _channel.receiveBroadcastStream().expand((raw) {
    if (raw is! Map) return const <PackageEvent>[];
    final package = raw['package'];
    final kind = PackageEventKind.values.asNameMap()[raw['kind']];
    if (package is! String || kind == null) return const <PackageEvent>[];
    return [PackageEvent(kind, package)];
  });
}
