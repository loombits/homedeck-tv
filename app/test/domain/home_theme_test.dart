import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/home_theme.dart';

void main() {
  group('HomeTheme.of', () {
    test('Auto: Christmas Wonderland from 1 December to 31 January, the original sky the rest of the year', () {
      expect(HomeTheme.of(ThemeChoice.auto, DateTime(2026, 11, 30, 23, 59)), HomeTheme.original);
      expect(HomeTheme.of(ThemeChoice.auto, DateTime(2026, 12, 1)), HomeTheme.christmas);
      expect(HomeTheme.of(ThemeChoice.auto, DateTime(2026, 12, 25, 12)), HomeTheme.christmas);
      expect(HomeTheme.of(ThemeChoice.auto, DateTime(2026, 12, 31, 23, 59)), HomeTheme.christmas);
      expect(HomeTheme.of(ThemeChoice.auto, DateTime(2027, 1, 1)), HomeTheme.christmas);
      expect(HomeTheme.of(ThemeChoice.auto, DateTime(2027, 1, 31, 23, 59)), HomeTheme.christmas);
      expect(HomeTheme.of(ThemeChoice.auto, DateTime(2027, 2, 1)), HomeTheme.original);
      expect(HomeTheme.of(ThemeChoice.auto, DateTime(2027, 7, 4)), HomeTheme.original);
    });

    test('Original and Christmas hold all year', () {
      for (final month in [1, 6, 12]) {
        expect(HomeTheme.of(ThemeChoice.original, DateTime(2026, month, 10)), HomeTheme.original);
        expect(HomeTheme.of(ThemeChoice.christmas, DateTime(2026, month, 10)), HomeTheme.christmas);
      }
    });
  });

  group('ThemeChoice in settings', () {
    test('defaults to Auto, also for a settings file written before 1.5.0', () {
      expect(const AppSettings().theme, ThemeChoice.auto);
      expect(AppSettings.fromJson({'schema': 1})!.theme, ThemeChoice.auto);
    });

    test('saves and reads back; an unknown value reads as Auto', () {
      for (final choice in ThemeChoice.values) {
        final json = const AppSettings().copyWith(theme: choice).toJson();
        expect(json['theme'], choice.name);
        expect(AppSettings.fromJson(json)!.theme, choice);
      }
      expect(AppSettings.fromJson({'schema': 1, 'theme': 'easter'})!.theme, ThemeChoice.auto);
      expect(AppSettings.fromJson({'schema': 1, 'theme': 3})!.theme, ThemeChoice.auto);
    });

    test('OK steps Auto → Original → Christmas → Auto', () {
      expect(ThemeChoice.auto.next, ThemeChoice.original);
      expect(ThemeChoice.original.next, ThemeChoice.christmas);
      expect(ThemeChoice.christmas.next, ThemeChoice.auto);
    });

    test('kept when other settings change or a city is picked', () {
      const s = AppSettings(theme: ThemeChoice.christmas);
      expect(s.copyWith(dim: 20).theme, ThemeChoice.christmas);
      expect(s.withCity(const GeoPlace(name: 'London', lat: 51.5, lon: -0.1)).theme, ThemeChoice.christmas);
    });
  });
}
