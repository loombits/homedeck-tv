import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/settings_providers.dart';
import '../../domain/time_text.dart';
import '../../ui/hd_tokens.dart';
import 'weather_icons.dart';

/// Top-right corner: 12-hour clock, date (if on) and the current weather (if on and a reading exists),
/// with "updated 3:30 PM" under an old reading. Focusable (Up from the dock): a 3 px white outline
/// round the whole block. In Full motion the minute digits cross-fade (250 ms). Sits on a soft dark
/// panel with every line in white, so it reads over any cloud in either theme.
class ClockWeatherCorner extends ConsumerWidget {
  const ClockWeatherCorner({super.key, this.focused = false});

  static const clockFade = Duration(milliseconds: 250);

  final bool focused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value;
    final showDate = ref.watch(settingsProvider.select((s) => s.showDate));
    final showWeather = ref.watch(settingsProvider.select((s) => s.showWeather));
    final weather = ref.watch(weatherProvider);
    final fade = ref.watch(motionEffectsProvider).clockFade;
    final reading = showWeather ? weather.reading : null;
    final clock = now == null ? '' : TimeText.clock(now);
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        decoration: BoxDecoration(
          color: HdTokens.cornerScrim,
          borderRadius: BorderRadius.circular(HdTokens.panelRadius),
          boxShadow: HdTokens.cornerShadow,
          border: Border.all(color: focused ? HdTokens.focus : Colors.transparent, width: 3),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: fade ? clockFade : Duration.zero,
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.centerRight, children: [...previous, ?current]),
              child: Text(clock, key: ValueKey(clock), style: HdTokens.clock),
            ),
            if (showDate && now != null) Text(TimeText.date(now), style: HdTokens.tileLabel),
            if (reading != null) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(WeatherIcons.of(reading.kind, isDay: reading.isDay), size: 32, color: HdTokens.textPrimary),
                  const SizedBox(width: 10),
                  Text(reading.temperatureText, style: HdTokens.tileLabel),
                ],
              ),
              if (now != null && weather.isStale(now))
                Text(
                  TimeText.updated(reading.fetchedAt, now),
                  style: HdTokens.secondary.copyWith(color: HdTokens.textPrimary),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
