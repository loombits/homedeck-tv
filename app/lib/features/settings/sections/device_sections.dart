import 'package:flutter/material.dart';

import '../../../domain/app_settings.dart';
import '../../../domain/device_type.dart';
import '../../../platform/launcher_channel.dart';
import '../../../ui/hd_notice.dart';
import '../../../ui/hd_tokens.dart';
import '../pane.dart';
import '../settings_section.dart';

// Settings sections that depend on the TV: Screensaver (Shield and other TVs), Home button (both,
// with different steps) and Amazon home (Fire TV). See design/functional/home-button.md and
// screensaver-and-scope.md.

/// "HomeDeck is your home screen" / "Home catcher is on" etc., and whether that is the good state.
(String, bool) homeStatusText(DeviceType device, HomeStatus? status) {
  if (status == null) return ('Checking…', false);
  if (device == DeviceType.fireTv) {
    return switch (status.catcher) {
      CatcherStatus.on => ('Home catcher is on', true),
      CatcherStatus.off => ('Home catcher is off', false),
      CatcherStatus.notSetUp => ('Home catcher is not set up', false),
    };
  }
  return status.isDefaultHome ? ('HomeDeck is your home screen', true) : ('Not your home screen yet', false);
}

/// The one-time PC setup steps for this TV.
List<String> homeSetupSteps(DeviceType device) => device == DeviceType.fireTv
    ? const [
        '1. On the TV: Settings → My Fire TV → About. Press OK on the device name 7 times.',
        '2. My Fire TV → Developer Options: turn on ADB debugging. The IP address is in About → Network.',
        '3. On the PC: run setup-firetv.ps1 (in the tools folder) and type the IP address.',
        '4. Afterwards, turn ADB debugging off again.',
      ]
    : const [
        '1. On the TV: Settings → Device Preferences → About. Press OK on Build 7 times.',
        '2. Device Preferences → Developer options: turn on Network debugging and note the IP address.',
        '3. On the PC: run setup-shield.ps1 (in the tools folder) and type the IP address.',
        '4. Press Home on the remote. If asked, pick HomeDeck and choose Always.',
        '5. Afterwards, turn Network debugging off again.',
      ];

/// Green or amber dot in front of a status line.
class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.good});

  final bool good;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: good ? const Color(0xFF4CC38A) : const Color(0xFFF5B13D), shape: BoxShape.circle),
    child: const SizedBox.square(dimension: 18),
  );
}

final homeButtonSection = SettingsSection('Home button', (c) {
  final status = c.ref.watch(homeStatusProvider).value;
  final (line, good) = homeStatusText(c.device, status);
  final fireTv = c.device == DeviceType.fireTv;
  return [
    PaneText(
      line,
      style: HdTokens.menuItem,
      leading: StatusDot(good: good),
    ),
    if (fireTv) ...[
      PaneRow.toggle(
        'Home catcher',
        on: status?.catcher == CatcherStatus.on,
        enabled: status != null && status.catcher != CatcherStatus.notSetUp,
        reason: 'Run setup-firetv.ps1 from a PC first',
        detail: 'Opens HomeDeck when Amazon\'s home screen appears',
        onChanged: (on) async {
          // The Android side keeps the catcher switch; the status line reads it back.
          await c.channel.setCatcherEnabled(on);
          if (!c.context.mounted) return;
          c.ref.invalidate(homeStatusProvider);
        },
      ),
    ],
    const PaneText('One-time setup from a PC:', style: HdTokens.body, top: 24),
    for (final step in homeSetupSteps(c.device)) PaneText(step, top: 8),
    if (fireTv)
      const PaneText(
        'If the Home catcher stops working after a Fire TV update, run setup-firetv.ps1 again. Another '
        'option is a button-remapping app that makes one of the remote\'s buttons open HomeDeck.',
        top: 24,
      ),
    PaneRow('Check again', onOk: () => c.ref.invalidate(homeStatusProvider)),
  ];
});

final amazonHomeSection = SettingsSection(
  'Amazon home',
  (c) => [
    const PaneText(
      'Some things live only in Amazon\'s home screen, such as Prime Video profiles, the Amazon Photos '
      'screensaver and notifications. This opens it and pauses the Home catcher for 2 minutes.',
    ),
    PaneRow(
      'Open Amazon home',
      onOk: () async {
        if (!await c.channel.openAmazonHome()) c.toast.show("Couldn't open Amazon's home screen");
      },
    ),
  ],
);

final screensaverSection = SettingsSection('Screensaver', (c) {
  final s = c.settings;
  final status = c.ref.watch(screensaverStatusProvider).value;
  final choice = ScreensaverChoice.of(s);
  final String? line = !s.screensaverEnabled || status == null
      ? null
      : status.isActive
      ? 'In use as the TV\'s screensaver'
      : 'Not selected in the Shield\'s screensaver settings';
  return [
    // OK steps through Animation → Solid background → Device default.
    PaneRow('Screensaver', value: choice.label, detail: line, onOk: () => _choose(c, choice.next)),
    const PaneText(
      'Animation and Solid background: HomeDeck\'s big clock with the date and weather, moving a little '
      'every minute, over the home screen\'s moving sky or on plain dark. The TV decides when it starts '
      '(its own screen saver timer).',
      top: 16,
    ),
    const PaneText('Device default: the TV\'s own screensaver; HomeDeck stays out of it.'),
  ];
});

/// Without the permission on a TV whose screensaver list cannot be opened (Google TV): the switch stays off.
const _noSettingsPage = "Couldn't open this TV's screensaver list. Run setup-shield.ps1 on the PC, then try again.";

/// Animation ↔ Solid background only changes the saved look; to or from Device default HomeDeck stops or
/// starts being the TV's screensaver (the system setting is switched, or the TV's list opens).
/// True while a switch to or from Device default runs; a second OK meanwhile is ignored.
bool _switching = false;

Future<void> _choose(SectionContext c, ScreensaverChoice next) async {
  if (_switching) return;
  _switching = true;
  try {
    await _apply(c, next);
  } finally {
    _switching = false;
  }
}

Future<void> _apply(SectionContext c, ScreensaverChoice next) async {
  final background = next.background;
  if (background == null) return _turnOff(c);
  if (c.settings.screensaverEnabled) return c.update((s) => s.copyWith(screensaverBackground: background));
  return _turnOn(c, background);
}

Future<void> _turnOn(SectionContext c, ScreensaverBackground background) async {
  final status = await c.channel.screensaverStatus();
  if (!c.context.mounted) return;
  if (!status.canSwitch) {
    await showNotice(
      c.context,
      title: 'Pick HomeDeck Clock',
      body: 'Choose HomeDeck Clock in the list, then press Back.',
    );
    if (!c.context.mounted) return;
  }
  final result = await c.channel.setScreensaverEnabled(true);
  if (!c.context.mounted) return;
  switch (result.mode) {
    case ScreensaverSwitchMode.switched:
      // Keep an earlier saved one if ours was already active (nothing new to remember).
      c.update(
        (s) => s.copyWith(
          screensaverEnabled: true,
          screensaverBackground: background,
          previousScreensaverComponent: result.previous ?? s.previousScreensaverComponent,
        ),
      );
      c.toast.show('HomeDeck screensaver is on.');
    case ScreensaverSwitchMode.openedSettings:
      c.update((s) => s.copyWith(screensaverEnabled: true, screensaverBackground: background));
    case ScreensaverSwitchMode.unsupported:
      c.toast.show('Not available on this TV');
    case ScreensaverSwitchMode.noSettingsPage:
      c.toast.show(_noSettingsPage);
  }
  c.ref.invalidate(screensaverStatusProvider);
}

/// Without the permission HomeDeck cannot put the old screensaver back itself: if ours is still the
/// TV's screensaver, the Android side opens the TV's Screen saver settings so the user picks another.
Future<void> _turnOff(SectionContext c) async {
  final status = await c.channel.screensaverStatus();
  if (!c.context.mounted) return;
  final mustPick = !status.canSwitch && status.isActive;
  if (mustPick) {
    await showNotice(
      c.context,
      title: 'Pick another screensaver',
      body: "HomeDeck Clock is still the TV's screensaver. Choose another one in the list, then press Back.",
    );
    if (!c.context.mounted) return;
  }
  final result = await c.channel.setScreensaverEnabled(false, previous: c.settings.previousScreensaverComponent);
  if (!c.context.mounted) return;
  c.update((s) => s.copyWith(screensaverEnabled: false, previousScreensaverComponent: null));
  switch (result.mode) {
    case ScreensaverSwitchMode.switched:
      c.toast.show("HomeDeck screensaver is off. The TV's own one is back.");
    case ScreensaverSwitchMode.openedSettings:
      if (!mustPick) c.toast.show("Pick another screensaver in the TV's settings.");
    case ScreensaverSwitchMode.unsupported:
      break;
    case ScreensaverSwitchMode.noSettingsPage:
      c.toast.show(_noSettingsPage);
  }
  c.ref.invalidate(screensaverStatusProvider);
}
