import 'package:flutter/material.dart';

import '../../ui/hd_tokens.dart';

/// Small round TV settings button in the top-right corner, left of the clock: a white gear on a soft
/// dark circle, readable over any cloud.
class TvSettingsButton extends StatelessWidget {
  const TvSettingsButton({super.key, this.focused = false});

  final bool focused;

  @override
  Widget build(BuildContext context) {
    // Named for screen readers: the icon alone says nothing, and the dock's gear opens HomeDeck's own Settings.
    return Semantics(
      label: 'TV settings',
      button: true,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: HdTokens.cornerScrim,
          boxShadow: HdTokens.cornerShadow,
          border: Border.all(color: focused ? HdTokens.focus : Colors.transparent, width: 3),
        ),
        child: const Icon(Icons.settings, size: 32, color: HdTokens.textPrimary),
      ),
    );
  }
}
