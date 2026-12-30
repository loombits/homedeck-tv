/// One launchable app as reported by `listApps` over the platform channel.
class AppEntry {
  const AppEntry({
    required this.packageName,
    required this.label,
    this.activity = '',
    this.isSystem = false,
    this.hasBanner = false,
    this.versionCode = 0,
  });

  /// Builds an entry from a `listApps` map; returns null when the map has no package name.
  static AppEntry? fromMap(Map<Object?, Object?> map) {
    final packageName = map['package'];
    if (packageName is! String || packageName.isEmpty) return null;
    final label = map['label'];
    return AppEntry(
      packageName: packageName,
      label: label is String && label.isNotEmpty ? label : packageName,
      activity: map['activity'] as String? ?? '',
      isSystem: map['isSystem'] == true,
      hasBanner: map['hasBanner'] == true,
      versionCode: (map['versionCode'] as num?)?.toInt() ?? 0,
    );
  }

  final String packageName;
  final String label;
  final String activity;
  final bool isSystem;
  final bool hasBanner;
  final int versionCode;

  @override
  bool operator ==(Object other) =>
      other is AppEntry &&
      other.packageName == packageName &&
      other.label == label &&
      other.activity == activity &&
      other.isSystem == isSystem &&
      other.hasBanner == hasBanner &&
      other.versionCode == versionCode;

  @override
  int get hashCode => Object.hash(packageName, label, activity, isSystem, hasBanner, versionCode);

  @override
  String toString() => 'AppEntry($packageName)';
}
