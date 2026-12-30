import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/settings_providers.dart';
import '../../domain/device_type.dart';
import '../../ui/hd_toast.dart';
import '../../ui/hd_tokens.dart';
import '../app_menu/long_press_detector.dart';
import '../home/wallpaper_layer.dart';
import 'pane.dart';
import 'settings_section.dart';

/// Settings: section list on the left, the highlighted section's pane on the right, over a darker
/// wallpaper. Up / Down move through the list; Right or OK enters the pane; inside it Up / Down move
/// between rows, Left / Right work sliders and choice strips (or Left leaves), OK acts and Back leaves.
/// Back from the list returns to the home screen. Every change applies and saves at once.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _toast = ToastController();
  final _paneScroll = ScrollController();
  late final AppLifecycleListener _lifecycle;
  final _itemKeys = <int, GlobalKey>{};

  int _section = 0;
  bool _inPane = false;
  int _item = 0;
  int _choice = 0;
  List<PaneItem> _items = const [];
  int _sectionCount = 0;

  @override
  void initState() {
    super.initState();
    // Coming back from the TV's own settings (screensaver picker): re-check the statuses.
    _lifecycle = AppLifecycleListener(onResume: _recheck);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _toast.dispose();
    _paneScroll.dispose();
    super.dispose();
  }

  void _recheck() {
    ref.invalidate(homeStatusProvider);
    ref.invalidate(screensaverStatusProvider);
  }

  bool _isBack(LogicalKeyboardKey key) => key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    // Only a fresh press acts on OK and Back; arrows also act on key-repeat.
    if ((_isBack(key) || LongPressDetector.isOk(key)) && event is! KeyDownEvent) return KeyEventResult.handled;
    if (_inPane) {
      _onPaneKey(key);
    } else {
      _onListKey(key);
    }
    return KeyEventResult.handled;
  }

  void _onListKey(LogicalKeyboardKey key) {
    if (_isBack(key)) {
      Navigator.of(context).pop();
    } else if (key == LogicalKeyboardKey.arrowUp && _section > 0) {
      setState(() => _section--);
      _paneScroll.jumpTo(0);
    } else if (key == LogicalKeyboardKey.arrowDown && _section < _sectionCount - 1) {
      setState(() => _section++);
      _paneScroll.jumpTo(0);
    } else if (key == LogicalKeyboardKey.arrowRight || LongPressDetector.isOk(key)) {
      final first = _nextFocusable(-1, 1);
      if (first != null) _focusItem(first, enter: true);
    }
  }

  void _onPaneKey(LogicalKeyboardKey key) {
    final item = _item < _items.length ? _items[_item] : null;
    if (_isBack(key) || item == null) {
      setState(() => _inPane = false);
    } else if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.arrowDown) {
      final next = _nextFocusable(_item, key == LogicalKeyboardKey.arrowUp ? -1 : 1);
      if (next != null) _focusItem(next, up: key == LogicalKeyboardKey.arrowUp);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      switch (item) {
        case PaneChoices() when _choice > 0:
          setState(() => _choice--);
        case PaneRow(:final onLeft?):
          onLeft();
        case _:
          setState(() => _inPane = false);
      }
    } else if (key == LogicalKeyboardKey.arrowRight) {
      switch (item) {
        case PaneChoices(:final choices) when _choice < choices.length - 1:
          setState(() => _choice++);
        case PaneRow(:final onRight?):
          onRight();
        case _:
      }
    } else if (LongPressDetector.isOk(key)) {
      switch (item) {
        case PaneChoices(:final onPick):
          onPick(_choice);
        case PaneRow(:final onOk?):
          onOk();
        case _:
      }
    }
  }

  int? _nextFocusable(int from, int step) {
    for (var i = from + step; i >= 0 && i < _items.length; i += step) {
      if (_items[i].focusable) return i;
    }
    return null;
  }

  void _focusItem(int index, {bool enter = false, bool up = false}) {
    setState(() {
      _inPane = true;
      _item = index;
      final item = _items[index];
      if (item is PaneChoices) _choice = item.selectedIndex;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final itemContext = _itemKeys[index]?.currentContext;
      if (itemContext == null || !itemContext.mounted) return;
      Scrollable.ensureVisible(
        itemContext,
        alignmentPolicy: up
            ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
            : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final device = ref.watch(deviceProvider).value ?? DeviceType.other;
    final sections = SettingsSection.forDevice(device);
    _sectionCount = sections.length;
    _section = _section.clamp(0, sections.length - 1);
    final c = SectionContext(context: context, ref: ref, settings: settings, device: device, toast: _toast);
    _items = sections[_section].items(c);
    // A row that disappeared or became disabled (an app was unhidden): move to the nearest usable one.
    if (_inPane && (_item >= _items.length || !_items[_item].focusable)) {
      final next = _nextFocusable(_item.clamp(0, _items.length), -1) ?? _nextFocusable(-1, 1);
      if (next == null) {
        _inPane = false;
      } else {
        _item = next;
      }
    }

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        color: HdTokens.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // A darker wallpaper: the usual dim plus an extra 30% black. Changes live with the dim slider.
            const WallpaperLayer(),
            const ColoredBox(color: Color(0x4D000000)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: HdTokens.marginH, vertical: HdTokens.marginV),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: HdTokens.settingsListWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Padding(
                          padding: EdgeInsets.fromLTRB(28, 0, 28, 24),
                          child: Text('Settings', style: HdTokens.title),
                        ),
                        for (final (i, section) in sections.indexed)
                          _SectionPill(
                            label: section.title,
                            focused: !_inPane && i == _section,
                            open: _inPane && i == _section,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
                      decoration: BoxDecoration(
                        color: HdTokens.panel,
                        borderRadius: BorderRadius.circular(HdTokens.panelRadius),
                      ),
                      child: SingleChildScrollView(
                        controller: _paneScroll,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(vertical: HdTokens.rowInset),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [for (final (i, item) in _items.indexed) _buildItem(i, item)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            HdToast(controller: _toast),
          ],
        ),
      ),
    );
  }

  Widget _buildItem(int index, PaneItem item) {
    final focused = _inPane && index == _item;
    final key = _itemKeys.putIfAbsent(index, GlobalKey.new);
    return KeyedSubtree(
      key: key,
      child: switch (item) {
        PaneText(:final text, :final style, :final top, :final leading) => Padding(
          padding: EdgeInsets.fromLTRB(28, top, 28, 4),
          child: Row(
            children: [
              if (leading != null) ...[leading, const SizedBox(width: 16)],
              Expanded(child: Text(text, style: style)),
            ],
          ),
        ),
        PaneRow() => PaneRowView(row: item, focused: focused),
        PaneChoices() => PaneChoicesView(item: item, focusedChoice: focused ? _choice : null),
      },
    );
  }
}

/// A section in the left list: white pill when highlighted; a quiet tile colour while its pane is open.
class _SectionPill extends StatelessWidget {
  const _SectionPill({required this.label, required this.focused, required this.open});

  final String label;
  final bool focused;
  final bool open;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: HdTokens.settingsRowHeight),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: focused
            ? HdTokens.focus
            : open
            ? HdTokens.tile
            : null,
        borderRadius: BorderRadius.circular(HdTokens.pillRadius),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: HdTokens.menuItem.copyWith(color: focused ? HdTokens.background : HdTokens.textPrimary),
      ),
    );
  }
}
