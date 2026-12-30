import 'package:flutter/material.dart';

import 'hd_tokens.dart';

/// A list or menu row. Focused: white filled pill with dark text (Apple TV style). Unfocused: no background.
/// A disabled row is greyed out and can show its reason underneath ("Dock is full (8 apps)").
class FocusPill extends StatelessWidget {
  const FocusPill({super.key, required this.label, required this.focused, this.enabled = true, this.reason});

  final String label;
  final bool focused;
  final bool enabled;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final colour = !enabled
        ? HdTokens.textDisabled
        : focused
        ? HdTokens.background
        : HdTokens.textPrimary;
    return Container(
      constraints: const BoxConstraints(minHeight: HdTokens.settingsRowHeight),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: focused && enabled ? HdTokens.focus : null,
        borderRadius: BorderRadius.circular(HdTokens.pillRadius),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: HdTokens.menuItem.copyWith(color: colour),
          ),
          if (reason case final reason?) Text(reason, style: HdTokens.secondary),
        ],
      ),
    );
  }
}
