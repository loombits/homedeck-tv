import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/app_entry.dart';
import '../../../ui/hd_tokens.dart';
import '../../home/app_tile.dart';
import '../pane.dart';
import '../settings_section.dart';

/// Settings → Hidden apps: every hidden app by name; OK puts it back at the end of the grid.
final hiddenAppsSection = SettingsSection('Hidden apps', (c) {
  final snapshot = c.ref.watch(appsProvider).value;
  final hidden = [for (final package in snapshot?.layout.hidden ?? const <String>[]) ?snapshot?.apps[package]]
    ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  if (hidden.isEmpty) return const [PaneText('No hidden apps. Hide an app from its options menu (long-press OK).')];
  return [
    for (final app in hidden)
      PaneRow(
        app.label,
        leading: _SmallIcon(app: app),
        detail: 'Press OK to show it again',
        onOk: () {
          c.ref.read(appsProvider.notifier).unhide(app.packageName);
          c.toast.show('${app.label} is back on the home screen.');
        },
      ),
  ];
});

class _SmallIcon extends ConsumerWidget {
  const _SmallIcon({required this.app});

  final AppEntry app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final art = ref.watch(tileArtProvider(app)).value;
    return SizedBox(
      width: 86,
      height: 48,
      child: art == null
          ? const DecoratedBox(decoration: BoxDecoration(color: HdTokens.tile))
          : ArtImage(
              bytes: art.bytes,
              cacheWidth: (86 * MediaQuery.devicePixelRatioOf(context)).round(),
              fit: art.wide ? BoxFit.cover : BoxFit.contain,
            ),
    );
  }
}
