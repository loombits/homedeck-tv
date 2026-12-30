import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_providers.dart';
import '../../data/weather_service.dart';
import '../../domain/app_settings.dart';
import '../../ui/focus_pill.dart';
import '../../ui/hd_tokens.dart';
import '../app_menu/long_press_detector.dart';

/// The big-key keyboard: three rows of letters and marks, then Space / Delete / Search.
abstract final class CityKeys {
  static const rows = [
    ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'],
    ['K', 'L', 'M', 'N', 'O', 'P', 'Q', 'R', 'S', 'T'],
    ['U', 'V', 'W', 'X', 'Y', 'Z', '-', "'", '.', ','],
    [space, delete, search],
  ];
  static const space = 'Space';
  static const delete = 'Delete';
  static const search = 'Search';
  static const columns = 10;
  static const key = 72.0;
  static const gap = 12.0;
  static const maxLength = 60;

  /// Width of key [col] in [row] in columns (the last row's three keys share the 10 columns).
  static int span(int row, int col) => row < 3 ? 1 : (col == 0 ? 4 : 3);

  /// The column a key starts at, for moving Up / Down between rows of different widths.
  static int startColumn(int row, int col) => row < 3 ? col : const [0, 4, 7][col];

  static int keyAtColumn(int row, int column) {
    if (row < 3) return column;
    return column < 4 ? 0 : (column < 7 ? 1 : 2);
  }
}

/// Weather city search, reached from Settings → Weather → City and from first run. The user types with
/// the remote on HomeDeck's own big-key keyboard, presses Search, and picks one of up to 5 places on the
/// right. Returns the picked [GeoPlace], or null on Back.
class CitySearchScreen extends ConsumerStatefulWidget {
  const CitySearchScreen({super.key});

  @override
  ConsumerState<CitySearchScreen> createState() => _CitySearchScreenState();
}

class _CitySearchScreenState extends ConsumerState<CitySearchScreen> {
  String _query = '';
  int _row = 0;
  int _col = 0;

  /// Highlighted result, or null while the keyboard has the highlight.
  int? _result;
  List<GeoPlace> _places = const [];
  String? _message;
  bool _searching = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape) {
      if (event is! KeyDownEvent) return KeyEventResult.handled;
      if (_result != null) {
        setState(() => _result = null);
      } else {
        Navigator.of(context).pop();
      }
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _vertical(-1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _vertical(1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _horizontal(-1);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      _horizontal(1);
    } else if (LongPressDetector.isOk(key)) {
      if (event is KeyDownEvent) _activate();
    } else if (key == LogicalKeyboardKey.backspace) {
      _type(CityKeys.delete);
    } else if (event.character case final c? when RegExp(r"^[a-zA-Z \-'.,]$").hasMatch(c)) {
      // A real keyboard or a remote with letter keys also works.
      _type(c == ' ' ? CityKeys.space : c.toUpperCase());
    }
    return KeyEventResult.handled;
  }

  void _vertical(int delta) {
    final result = _result;
    if (result != null) {
      setState(() => _result = (result + delta).clamp(0, _places.length - 1));
      return;
    }
    final row = (_row + delta).clamp(0, CityKeys.rows.length - 1);
    if (row == _row) return;
    setState(() {
      _col = CityKeys.keyAtColumn(row, CityKeys.startColumn(_row, _col));
      _row = row;
    });
  }

  void _horizontal(int delta) {
    if (_result != null) {
      if (delta < 0) setState(() => _result = null);
      return;
    }
    final col = _col + delta;
    if (col >= CityKeys.rows[_row].length) {
      if (_places.isNotEmpty) setState(() => _result = 0);
      return;
    }
    if (col >= 0) setState(() => _col = col);
  }

  void _activate() {
    final result = _result;
    if (result != null) return Navigator.of(context).pop(_places[result]);
    _type(CityKeys.rows[_row][_col]);
  }

  void _type(String key) {
    switch (key) {
      case CityKeys.search:
        unawaited(_search());
      case CityKeys.delete:
        if (_query.isNotEmpty) setState(() => _query = _query.substring(0, _query.length - 1));
      case CityKeys.space:
        if (_query.isNotEmpty && !_query.endsWith(' ') && _query.length < CityKeys.maxLength) {
          setState(() => _query += ' ');
        }
      default:
        if (_query.length < CityKeys.maxLength) {
          // Capital first letter of each word, lower case after.
          final lower = _query.isNotEmpty && !_query.endsWith(' ') && !_query.endsWith('-');
          setState(() => _query += lower ? key.toLowerCase() : key);
        }
    }
  }

  Future<void> _search() async {
    if (_query.trim().isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _message = 'Searching…';
    });
    List<GeoPlace> places = const [];
    String? message;
    try {
      places = await ref.read(weatherServiceProvider).searchCity(_query);
      if (places.isEmpty) message = 'No place found with that name. Check the spelling and try again.';
    } on WeatherNetworkException {
      message = "Can't search right now. Check the TV's internet connection.";
    }
    if (!mounted) return;
    setState(() {
      _searching = false;
      _places = places;
      _message = message;
      _result = places.isEmpty ? null : 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        color: HdTokens.background,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: HdTokens.marginH, vertical: HdTokens.marginV),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Type your city', style: HdTokens.title),
              const SizedBox(height: 8),
              const Text('Use the arrows and OK, then choose Search.', style: HdTokens.bodySecondary),
              const SizedBox(height: 32),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _QueryBox(text: _query),
                      const SizedBox(height: 24),
                      _Keyboard(row: _row, col: _result == null ? _col : null),
                    ],
                  ),
                  const SizedBox(width: 64),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_message case final message?)
                          Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(message, style: HdTokens.body),
                          ),
                        for (final (i, place) in _places.indexed) FocusPill(label: place.name, focused: _result == i),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QueryBox extends StatelessWidget {
  const _QueryBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    const width = CityKeys.columns * CityKeys.key + (CityKeys.columns - 1) * CityKeys.gap;
    return Container(
      width: width,
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(color: HdTokens.tile, borderRadius: BorderRadius.circular(HdTokens.pillRadius)),
      child: Text(text.isEmpty ? 'City name' : '$text|', style: text.isEmpty ? HdTokens.bodySecondary : HdTokens.body),
    );
  }
}

class _Keyboard extends StatelessWidget {
  const _Keyboard({required this.row, required this.col});

  final int row;

  /// Highlighted key in [row], or null when a result has the highlight.
  final int? col;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (r, keys) in CityKeys.rows.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: CityKeys.gap),
            child: Row(
              children: [
                for (final (c, label) in keys.indexed) ...[
                  if (c > 0) const SizedBox(width: CityKeys.gap),
                  _Key(label: label, span: CityKeys.span(r, c), focused: r == row && c == col),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.span, required this.focused});

  final String label;
  final int span;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: span * CityKeys.key + (span - 1) * CityKeys.gap,
      height: CityKeys.key,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: focused ? HdTokens.focus : HdTokens.tile,
        borderRadius: BorderRadius.circular(HdTokens.pillRadius),
      ),
      child: Text(
        label,
        style: HdTokens.menuItem.copyWith(color: focused ? HdTokens.background : HdTokens.textPrimary),
      ),
    );
  }
}
