import 'package:flutter/material.dart';

import 'hd_tokens.dart';

/// The one dark Material 3 theme. HomeDeck draws its own focus, so ripples, highlights and page
/// transition animations are all off.
abstract final class HdTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: HdTokens.accent,
      onPrimary: HdTokens.textPrimary,
      secondary: HdTokens.accent,
      onSecondary: HdTokens.textPrimary,
      surface: HdTokens.background,
      onSurface: HdTokens.textPrimary,
      onSurfaceVariant: HdTokens.textSecondary,
      error: HdTokens.errorText,
      onError: HdTokens.background,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: HdTokens.background,
      fontFamily: 'Inter',
      splashFactory: NoSplash.splashFactory,
      focusColor: Colors.transparent,
      hoverColor: Colors.transparent,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      textTheme: const TextTheme(
        displaySmall: HdTokens.shelfName,
        headlineMedium: HdTokens.title,
        titleLarge: HdTokens.menuItem,
        bodyLarge: HdTokens.body,
        labelLarge: HdTokens.tileLabel,
        bodyMedium: HdTokens.secondary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: _InstantPageTransition()}),
    );
  }
}

/// Screens switch at once: no zoom or fade over the whole screen (motion budget).
class _InstantPageTransition extends PageTransitionsBuilder {
  const _InstantPageTransition();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(_, _, _, _, Widget child) => child;
}
