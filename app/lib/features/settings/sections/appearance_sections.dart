import 'package:flutter/material.dart';

import '../../../domain/app_settings.dart';
import '../../../domain/motion_effects.dart';
import '../../../ui/hd_tokens.dart';
import '../../home/built_in_wallpapers.dart';
import '../pane.dart';
import '../settings_section.dart';
import '../storage_picker.dart';

/// Settings → Wallpaper: built-in set, pick from TV storage, dim level (design/functional/wallpaper.md).
/// Since 1.1.0 it shows behind Settings and the first-run screens; Home uses the weather sky.
final wallpaperSection = SettingsSection('Wallpaper', (c) {
  final current = c.settings.wallpaper;
  final dim = c.settings.dim;
  return [
    const PaneText('Shown behind Settings and the first-run screens. The home screen shows the weather sky.'),
    PaneChoices(
      'Built-in wallpapers',
      choices: [
        for (final spec in BuiltInWallpaperSpec.all)
          PaneChoice(
            label: spec.name,
            preview: BuiltInWallpaperView(spec: spec),
            selected: current is BuiltInWallpaper && current.id == spec.id,
          ),
      ],
      onPick: (i) => c.notifier.useBuiltInWallpaper(BuiltInWallpaperSpec.all[i].id),
    ),
    PaneRow(
      'Pick from TV storage',
      detail: current is FileWallpaper ? 'Now showing a picture from TV storage' : 'Pictures and Download folders',
      onOk: () => _pickFromStorage(c),
    ),
    PaneRow(
      'Dim level',
      value: '$dim%',
      onLeft: () => c.update((s) => s.copyWith(dim: s.dim - 10)),
      onRight: () => c.update((s) => s.copyWith(dim: s.dim + 10)),
      below: (focused) => DimTrack(dim: dim, focused: focused),
    ),
  ];
});

/// Settings → Theme: the home screen sky. Auto: Christmas Wonderland in December and January, the original sky the
/// rest of the year (design/functional/settings.md).
final themeSection = SettingsSection('Theme', (c) {
  final choice = c.settings.theme;
  return [
    PaneRow(
      'Theme',
      value: choice.label,
      detail: switch (choice) {
        ThemeChoice.auto => 'Christmas Wonderland in December and January, otherwise the original sky',
        ThemeChoice.original => 'The original weather sky all year',
        ThemeChoice.christmas => 'Christmas Wonderland all year',
      },
      onOk: () => c.update((s) => s.copyWith(theme: s.theme.next)),
    ),
    const PaneText(
      'Christmas Wonderland: a snowy paper-cut village with the same live weather. Birds fly by day; at night '
      'Santa flies over and the northern lights glow on clear nights.',
      top: 16,
    ),
    const PaneText('Press OK to switch: Auto, Original, Christmas.', style: HdTokens.secondary, top: 8),
  ];
});

Future<void> _pickFromStorage(SectionContext c) async {
  final jpeg = await Navigator.of(c.context).push(MaterialPageRoute(builder: (_) => const StoragePicker()));
  if (jpeg == null || !c.context.mounted) return;
  final saved = await c.notifier.useWallpaperPicture(jpeg);
  if (!c.context.mounted) return;
  if (!saved) c.toast.show("Couldn't use that picture. Try another one.");
}

/// The dim slider: an 8-step track 600 px wide, with Left / Right hints while highlighted.
class DimTrack extends StatelessWidget {
  const DimTrack({super.key, required this.dim, required this.focused});

  final int dim;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    const steps = AppSettings.maxDim ~/ 10;
    final filled = dim ~/ 10;
    final hint = focused ? HdTokens.textPrimary : Colors.transparent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 8),
      child: Row(
        children: [
          Icon(Icons.chevron_left, size: 36, color: hint),
          const SizedBox(width: 8),
          SizedBox(
            width: 600,
            height: 12,
            // Stretch: a childless DecoratedBox takes the smallest height it is allowed, so without it the
            // segments are 0 px tall and the track does not show.
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < steps; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: i < filled ? HdTokens.accent : HdTokens.tile,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, size: 36, color: hint),
        ],
      ),
    );
  }
}

/// Settings → Clock: show date. The time is always 12-hour.
final clockSection = SettingsSection(
  'Clock',
  (c) => [
    PaneRow.toggle(
      'Show date',
      on: c.settings.showDate,
      onChanged: (on) => c.update((s) => s.copyWith(showDate: on)),
    ),
    const PaneText('The time is always shown 12-hour with AM/PM, for example 3:30 PM.', top: 16),
  ],
);

/// Settings → Motion effects: Full or Reduced (default Full on every TV).
final motionSection = SettingsSection('Motion effects', (c) {
  final mode = MotionEffects.modeFor(c.settings.motion, c.device);
  final fallback = MotionEffects.defaultMode(c.device);
  return [
    PaneRow(
      'Motion effects',
      value: mode.label,
      detail: c.settings.motion == null ? 'The usual setting for this TV' : null,
      onOk: () => c.update((s) => s.copyWith(motion: mode == MotionMode.full ? MotionMode.reduced : MotionMode.full)),
    ),
    const PaneText(
      'Full: the highlight glides between tiles, a light sweeps across the chosen tile, the weather sky moves '
      '(clouds, birds, rain or snow) and the home screen fades in.',
      top: 16,
    ),
    const PaneText('Reduced: only the highlighted tile grows; the sky is a still picture. Smoother on slower TVs.'),
    PaneText('Usual setting for ${c.device.displayName}: ${fallback.label}.', style: HdTokens.secondary, top: 8),
  ];
});
