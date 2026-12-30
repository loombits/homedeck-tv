import 'package:flutter/material.dart';

import '../../../domain/app_settings.dart';
import '../city_search_screen.dart';
import '../pane.dart';
import '../settings_section.dart';

/// Settings → Weather: on/off, city, °C / °F (design/functional/weather.md).
final weatherSection = SettingsSection('Weather', (c) {
  final s = c.settings;
  return [
    PaneRow.toggle(
      'Show weather',
      on: s.weatherOn,
      enabled: s.hasCity,
      reason: 'Choose a city first',
      onChanged: (on) => c.update((s) => s.copyWith(weatherOn: on)),
    ),
    PaneRow('City', detail: s.weatherCity ?? 'Not set', onOk: () => _chooseCity(c)),
    PaneRow(
      'Units',
      value: s.units.symbol,
      onOk: () => c.update((s) => s.copyWith(units: s.units == TempUnits.c ? TempUnits.f : TempUnits.c)),
    ),
    const PaneText('Weather data by Open-Meteo.com. Only the place and the units are sent.', top: 16),
  ];
});

Future<void> _chooseCity(SectionContext c) async {
  final place = await Navigator.of(c.context).push(MaterialPageRoute(builder: (_) => const CitySearchScreen()));
  if (place != null) c.update((s) => s.withCity(place));
}
