import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/app_settings.dart';
import 'package:homedeck/domain/layout_state.dart';
import 'package:homedeck/features/home/clock_weather_corner.dart';
import 'package:homedeck/features/home/tv_settings_button.dart';
import 'package:homedeck/ui/hd_tokens.dart';

import '../helpers/fakes.dart';

double _luminance(double r, double g, double b) {
  double lin(double c) => c <= .03928 ? c / 12.92 : math.pow((c + .055) / 1.055, 2.4).toDouble();
  return .2126 * lin(r) + .7152 * lin(g) + .0722 * lin(b);
}

/// WCAG contrast of white text over [HdTokens.cornerScrim] laid on a background of grey level [under].
double whiteContrastOver(double under) {
  final a = HdTokens.cornerScrim.a;
  final shown = under * (1 - a); // the scrim is black
  final l = _luminance(shown, shown, shown);
  return 1.05 / (l + .05);
}

void main() {
  test('white on the corner panel reads at 4.5:1 or better even over a white cloud', () {
    expect(whiteContrastOver(1), greaterThanOrEqualTo(4.5));
    expect(whiteContrastOver(0xF6 / 255), greaterThanOrEqualTo(4.5));
  });

  testWidgets('clock corner and TV settings button: white on a soft dark panel, in both themes', (tester) async {
    for (final theme in [ThemeChoice.original, ThemeChoice.christmas]) {
      final home = HomeHarness(
        tester,
        apps: [app('a1'), app('g1')],
        layout: LayoutState(dock: ['a1'], order: ['g1']),
        settings: AppSettings(firstRunDone: true, theme: theme),
      );
      await home.pump();

      final panel = tester.widget<Container>(
        find.descendant(of: find.byType(ClockWeatherCorner), matching: find.byType(Container)).first,
      );
      expect((panel.decoration! as BoxDecoration).color, HdTokens.cornerScrim, reason: theme.name);
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byType(ClockWeatherCorner), matching: find.byType(Text)),
      )) {
        expect(text.style?.color, HdTokens.textPrimary, reason: '${theme.name}: ${text.data}');
      }

      final button = tester.widget<Container>(
        find.descendant(of: find.byType(TvSettingsButton), matching: find.byType(Container)).first,
      );
      expect((button.decoration! as BoxDecoration).color, HdTokens.cornerScrim, reason: theme.name);
      expect(
        tester.widget<Icon>(find.descendant(of: find.byType(TvSettingsButton), matching: find.byType(Icon))).color,
        HdTokens.textPrimary,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
