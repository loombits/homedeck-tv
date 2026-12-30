import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/app_entry.dart';
import '../../ui/focus_pill.dart';
import '../../ui/hd_tokens.dart';
import 'long_press_detector.dart';

enum AppOption { move, addToFavourites, removeFromFavourites, hide, appInfo, uninstall }

/// Opens the options menu for [app] and returns the chosen option, or null if closed with Back.
Future<AppOption?> showAppOptions(
  BuildContext context, {
  required AppEntry app,
  required bool inDock,
  required bool dockFull,
}) {
  return Navigator.of(context).push<AppOption>(
    PageRouteBuilder(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => AppOptionsMenu(app: app, inDock: inDock, dockFull: dockFull),
    ),
  );
}

/// Centred panel with the app's name and one option per line over a flat 60% black overlay.
/// Up / Down move (greyed-out options are skipped), OK chooses, Back closes.
class AppOptionsMenu extends StatefulWidget {
  const AppOptionsMenu({super.key, required this.app, required this.inDock, required this.dockFull});

  final AppEntry app;
  final bool inDock;
  final bool dockFull;

  @override
  State<AppOptionsMenu> createState() => _AppOptionsMenuState();
}

class _MenuItem {
  const _MenuItem(this.option, this.label, {this.enabled = true, this.reason});

  final AppOption option;
  final String label;
  final bool enabled;
  final String? reason;
}

class _AppOptionsMenuState extends State<AppOptionsMenu> {
  late final List<_MenuItem> _items = [
    const _MenuItem(AppOption.move, 'Move'),
    if (widget.inDock)
      const _MenuItem(AppOption.removeFromFavourites, 'Remove from favourites')
    else if (widget.dockFull)
      const _MenuItem(AppOption.addToFavourites, 'Add to favourites', enabled: false, reason: 'Dock is full (8 apps)')
    else
      const _MenuItem(AppOption.addToFavourites, 'Add to favourites'),
    const _MenuItem(AppOption.hide, 'Hide'),
    const _MenuItem(AppOption.appInfo, 'App info'),
    if (!widget.app.isSystem) const _MenuItem(AppOption.uninstall, 'Uninstall'),
  ];
  int _focused = 0;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyUpEvent) return KeyEventResult.handled;
    if (key == LogicalKeyboardKey.arrowUp) {
      _step(-1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _step(1);
    } else if (LongPressDetector.isOk(key)) {
      // Only a fresh press chooses: the OK that is still held from the long-press only repeats.
      if (event is KeyDownEvent) Navigator.of(context).pop(_items[_focused].option);
    } else if (key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) Navigator.of(context).pop();
    }
    return KeyEventResult.handled;
  }

  void _step(int delta) {
    for (var i = _focused + delta; i >= 0 && i < _items.length; i += delta) {
      if (_items[i].enabled) {
        setState(() => _focused = i);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        color: HdTokens.menuBarrier,
        child: Center(
          child: Container(
            width: HdTokens.menuWidth,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: HdTokens.panel, borderRadius: BorderRadius.circular(HdTokens.panelRadius)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
                  child: Text(widget.app.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: HdTokens.title),
                ),
                for (final (i, item) in _items.indexed)
                  FocusPill(label: item.label, focused: i == _focused, enabled: item.enabled, reason: item.reason),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
