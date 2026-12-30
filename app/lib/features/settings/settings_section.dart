import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/settings_providers.dart';
import '../../domain/app_settings.dart';
import '../../domain/device_type.dart';
import '../../platform/launcher_channel.dart';
import '../../ui/hd_toast.dart';
import 'pane.dart';
import 'sections/about_section.dart';
import 'sections/appearance_sections.dart';
import 'sections/device_sections.dart';
import 'sections/hidden_apps_section.dart';
import 'sections/weather_section.dart';

/// What a section needs to describe its pane and act on it.
class SectionContext {
  const SectionContext({
    required this.context,
    required this.ref,
    required this.settings,
    required this.device,
    required this.toast,
  });

  final BuildContext context;
  final WidgetRef ref;
  final AppSettings settings;
  final DeviceType device;
  final ToastController toast;

  LauncherChannel get channel => ref.read(launcherChannelProvider);

  SettingsNotifier get notifier => ref.read(settingsProvider.notifier);

  void update(AppSettings Function(AppSettings) change) => notifier.update(change);
}

/// One entry in the Settings list; [items] describes its right-hand pane for the current settings.
class SettingsSection {
  const SettingsSection(this.title, this.items);

  final String title;
  final List<PaneItem> Function(SectionContext c) items;

  /// The sections for this TV: Screensaver is not shown on Fire TV, Amazon home only on Fire TV.
  static List<SettingsSection> forDevice(DeviceType device) => [
    wallpaperSection,
    themeSection,
    weatherSection,
    clockSection,
    motionSection,
    hiddenAppsSection,
    if (device != DeviceType.fireTv) screensaverSection,
    homeButtonSection,
    if (device == DeviceType.fireTv) amazonHomeSection,
    aboutSection,
  ];
}

/// Whether HomeDeck is the default home (Shield and other TVs) or the Home catcher state (Fire TV).
/// Re-read each time Settings opens, on "Check again" and when HomeDeck comes back to the front.
class HomeStatus {
  const HomeStatus({this.isDefaultHome = false, this.catcher = CatcherStatus.notSetUp});

  final bool isDefaultHome;
  final CatcherStatus catcher;
}

final homeStatusProvider = FutureProvider.autoDispose<HomeStatus>((ref) async {
  final channel = ref.watch(launcherChannelProvider);
  final device = await ref.watch(deviceProvider.future);
  if (device == DeviceType.fireTv) return HomeStatus(catcher: await channel.catcherStatus());
  return HomeStatus(isDefaultHome: await channel.isDefaultHome());
});

final screensaverStatusProvider = FutureProvider.autoDispose<ScreensaverStatus>(
  (ref) => ref.watch(launcherChannelProvider).screensaverStatus(),
);
