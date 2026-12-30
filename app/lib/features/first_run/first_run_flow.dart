import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/settings_providers.dart';
import '../../domain/device_type.dart';
import '../../ui/focus_pill.dart';
import '../../ui/hd_tokens.dart';
import '../app_menu/long_press_detector.dart';
import '../home/wallpaper_layer.dart';
import '../settings/city_search_screen.dart';
import '../settings/sections/device_sections.dart';
import '../settings/settings_section.dart';

enum _Action { next, skip, typeCity, finish }

class _Button {
  const _Button(this.label, this.action);

  final String label;
  final _Action action;
}

/// The five welcome pages shown the first time HomeDeck opens (design/functional/first-run.md):
/// Welcome, Your TV, Home button, Weather, Done. Back on the first page leaves the steps; Back on later
/// pages goes to the previous one. Leaving or finishing sets `firstRunDone`, so they never show again.
class FirstRunFlow extends ConsumerStatefulWidget {
  const FirstRunFlow({super.key});

  static const pageCount = 5;

  @override
  ConsumerState<FirstRunFlow> createState() => _FirstRunFlowState();
}

class _FirstRunFlowState extends ConsumerState<FirstRunFlow> {
  int _page = 0;
  int _button = 0;

  List<_Button> get _buttons => switch (_page) {
    0 || 1 => const [_Button('Next', _Action.next)],
    2 => const [_Button('Next', _Action.next), _Button('Skip', _Action.skip)],
    3 => const [_Button('Type your city', _Action.typeCity), _Button('Skip', _Action.skip)],
    _ => const [_Button('Open the home screen', _Action.finish)],
  };

  void _finish() => ref.read(settingsProvider.notifier).update((s) => s.copyWith(firstRunDone: true));

  void _go(int page) => setState(() {
    _page = page;
    _button = 0;
  });

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape) {
      _page == 0 ? _finish() : _go(_page - 1);
    } else if (key == LogicalKeyboardKey.arrowLeft && _button > 0) {
      setState(() => _button--);
    } else if (key == LogicalKeyboardKey.arrowRight && _button < _buttons.length - 1) {
      setState(() => _button++);
    } else if (LongPressDetector.isOk(key)) {
      unawaited(_act(_buttons[_button].action));
    }
    return KeyEventResult.handled;
  }

  Future<void> _act(_Action action) async {
    switch (action) {
      case _Action.next || _Action.skip:
        _go(_page + 1);
      case _Action.finish:
        _finish();
      case _Action.typeCity:
        final place = await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CitySearchScreen()));
        if (place == null || !mounted) return;
        ref.read(settingsProvider.notifier).update((s) => s.withCity(place));
        _go(_page + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = ref.watch(deviceProvider).value;
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        color: HdTokens.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const WallpaperLayer(),
            Center(
              child: SizedBox(
                width: 1200,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ..._content(device),
                    const SizedBox(height: 48),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final (i, button) in _buttons.indexed) ...[
                          if (i > 0) const SizedBox(width: 24),
                          IntrinsicWidth(
                            child: FocusPill(label: button.label, focused: i == _button),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 32),
                    Text('${_page + 1} of ${FirstRunFlow.pageCount}', style: HdTokens.secondary),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(DeviceType? device) {
    Widget title(String text) => Text(text, textAlign: TextAlign.center, style: HdTokens.title);
    Widget body(String text) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Text(text, textAlign: TextAlign.center, style: HdTokens.body),
    );
    switch (_page) {
      case 0:
        return [title('Welcome to HomeDeck'), body('A clean home screen for your TV.')];
      case 1:
        return [
          title('Your TV'),
          body(switch (device) {
            DeviceType.fireTv => 'This looks like a Fire TV.',
            DeviceType.shield => 'This looks like an NVIDIA Shield.',
            DeviceType.other => 'This looks like an Android TV. HomeDeck treats it like the Shield.',
            null => 'Checking…',
          }),
        ];
      case 2:
        final kind = device ?? DeviceType.other;
        final (status, good) = homeStatusText(kind, ref.watch(homeStatusProvider).value);
        return [
          title('Home button'),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                StatusDot(good: good),
                const SizedBox(width: 16),
                Text(status, style: HdTokens.menuItem),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final step in homeSetupSteps(kind))
            Align(
              alignment: Alignment.centerLeft,
              child: Text(step, style: HdTokens.bodySecondary),
            ),
          body('This needs a PC. You can do this later from Settings → Home button.'),
        ];
      case 3:
        return [
          title('Weather (optional)'),
          body('Show the weather? Type your city.'),
          body('Weather data by Open-Meteo.com. Only the place is sent.'),
        ];
      default:
        return [title('All set'), body('Long-press OK on any app to add it to your favourites.')];
    }
  }
}
