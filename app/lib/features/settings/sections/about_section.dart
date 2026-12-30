import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../ui/hd_tokens.dart';
import '../pane.dart';
import '../settings_section.dart';

final packageInfoProvider = FutureProvider<PackageInfo>((ref) => PackageInfo.fromPlatform());

/// "1.0.0 (build 1)".
String versionText(PackageInfo info) => '${info.version} (build ${info.buildNumber})';

/// Settings → About: read only, apart from the licences list.
final aboutSection = SettingsSection('About', (c) {
  final info = c.ref.watch(packageInfoProvider).value;
  return [
    const PaneText('HomeDeck', style: HdTokens.title),
    PaneText(info == null ? '' : 'Version ${versionText(info)}', style: HdTokens.body, top: 8),
    PaneText('Running on ${c.device.displayName}', top: 24),
    const PaneText('A home screen for your TV. Sends nothing anywhere except the weather request.', top: 8),
    const PaneText('Free software under the GNU GPL 3, with no warranty.', style: HdTokens.secondary, top: 24),
    const PaneText('Source: github.com/loombits/homedeck-tv', style: HdTokens.secondary, top: 4),
    const PaneText('Weather data by Open-Meteo.com (CC BY 4.0)', style: HdTokens.secondary, top: 4),
    const PaneText('Layout ideas from cleanyourtv by Gathin23 (MIT licence)', style: HdTokens.secondary, top: 4),
    const PaneText('Font: Inter, SIL Open Font License 1.1', style: HdTokens.secondary, top: 4),
    const PaneText('Built-in wallpapers are drawn by HomeDeck itself.', style: HdTokens.secondary, top: 4),
    PaneRow(
      'Open-source licences',
      onOk: () => showLicensePage(
        context: c.context,
        applicationName: 'HomeDeck',
        applicationVersion: info == null ? null : versionText(info),
      ),
    ),
  ];
});
