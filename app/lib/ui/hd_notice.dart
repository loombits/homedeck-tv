import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'focus_pill.dart';
import 'hd_tokens.dart';

/// Shows a short note in a centred panel with one highlighted "OK" button. OK or Back closes it.
Future<void> showNotice(BuildContext context, {required String title, required String body}) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => _Notice(title: title, body: body),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        final key = event.logicalKey;
        final closes =
            key == LogicalKeyboardKey.select ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.gameButtonA ||
            key == LogicalKeyboardKey.goBack ||
            key == LogicalKeyboardKey.escape;
        if (closes && event is KeyDownEvent) Navigator.of(context).pop();
        return KeyEventResult.handled;
      },
      child: Material(
        color: HdTokens.menuBarrier,
        child: Center(
          child: Container(
            width: HdTokens.menuWidth + 160,
            padding: const EdgeInsets.all(48),
            decoration: BoxDecoration(color: HdTokens.panel, borderRadius: BorderRadius.circular(HdTokens.panelRadius)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: HdTokens.title),
                const SizedBox(height: 16),
                Text(body, style: HdTokens.body),
                const SizedBox(height: 32),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: IntrinsicWidth(child: FocusPill(label: 'OK', focused: true)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
