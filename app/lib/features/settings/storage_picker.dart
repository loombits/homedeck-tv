import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/lru_cache.dart';
import '../../data/providers.dart';
import '../../domain/device_type.dart';
import '../../platform/launcher_channel.dart';
import '../../ui/focus_pill.dart';
import '../../ui/hd_toast.dart';
import '../../ui/hd_tokens.dart';
import '../app_menu/long_press_detector.dart';
import '../home/app_tile.dart';

/// HomeDeck's own picture picker (Fire TV has no system one): thumbnails of the pictures in the TV's
/// Pictures and Download folders, newest first. Asks for permission the first time. Returns the chosen
/// picture as JPEG bytes already shrunk to at most 1920x1080, or null on Back.
class StoragePicker extends ConsumerStatefulWidget {
  const StoragePicker({super.key});

  static const columns = 4;
  static const thumbWidth = 360.0;
  static const thumbHeight = 203.0;
  static const gap = 32.0;

  @override
  ConsumerState<StoragePicker> createState() => _StoragePickerState();
}

enum _PickerState { loading, denied, empty, ready }

class _StoragePickerState extends ConsumerState<StoragePicker> {
  final _toast = ToastController();
  final _scroll = ScrollController();
  // About 40 thumbnails stay decoded-ready; scrolling back re-reads older ones.
  final _thumbs = LruCache<String, Future<Uint8List?>>(40);
  _PickerState _state = _PickerState.loading;
  List<StorageImage> _images = const [];
  int _focused = 0;
  bool _reading = false;

  LauncherChannel get _channel => ref.read(launcherChannelProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _toast.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _state = _PickerState.loading);
    if (!await _channel.requestImagePermission()) {
      if (mounted) setState(() => _state = _PickerState.denied);
      return;
    }
    final images = await _channel.listImages();
    if (!mounted) return;
    setState(() {
      _images = images;
      _focused = 0;
      _state = images.isEmpty ? _PickerState.empty : _PickerState.ready;
    });
  }

  Future<Uint8List?> _thumb(StorageImage image) {
    final cached = _thumbs[image.uri];
    if (cached != null) return cached;
    final loading = _channel.readImage(image.uri, maxWidth: 480, maxHeight: 270);
    _thumbs[image.uri] = loading;
    return loading;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) Navigator.of(context).pop();
    } else if (LongPressDetector.isOk(key)) {
      if (event is! KeyDownEvent) return KeyEventResult.handled;
      if (_state == _PickerState.denied) {
        unawaited(_load());
      } else if (_state == _PickerState.ready) {
        unawaited(_choose(_images[_focused]));
      }
    } else if (_state == _PickerState.ready) {
      const c = StoragePicker.columns;
      final next = switch (key) {
        LogicalKeyboardKey.arrowLeft when _focused % c > 0 => _focused - 1,
        LogicalKeyboardKey.arrowRight when _focused % c < c - 1 => _focused + 1,
        LogicalKeyboardKey.arrowUp => _focused - c,
        LogicalKeyboardKey.arrowDown => _focused + c,
        _ => _focused,
      };
      if (next >= 0 && next < _images.length && next != _focused) {
        setState(() => _focused = next);
        _reveal();
      } else if (key == LogicalKeyboardKey.arrowDown &&
          next >= _images.length &&
          _focused ~/ c < (_images.length - 1) ~/ c) {
        // Down from a row above a shorter last row: the last picture.
        setState(() => _focused = _images.length - 1);
        _reveal();
      }
    }
    return KeyEventResult.handled;
  }

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      const rowExtent = StoragePicker.thumbHeight + 48 + StoragePicker.gap;
      final top = (_focused ~/ StoragePicker.columns) * rowExtent;
      final position = _scroll.position;
      var offset = position.pixels;
      if (top < offset) offset = top;
      if (top + rowExtent > offset + position.viewportDimension) offset = top + rowExtent - position.viewportDimension;
      _scroll.jumpTo(offset.clamp(position.minScrollExtent, position.maxScrollExtent));
    });
  }

  Future<void> _choose(StorageImage image) async {
    if (_reading) return;
    _reading = true;
    final bytes = await _channel.readImage(image.uri, maxWidth: 1920, maxHeight: 1080);
    _reading = false;
    if (!mounted) return;
    if (bytes == null) {
      _toast.show("Couldn't use that picture. Try another one.");
    } else {
      Navigator.of(context).pop(bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fireTv = ref.watch(deviceProvider).value == DeviceType.fireTv;
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        color: HdTokens.background,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: HdTokens.marginH, vertical: HdTokens.marginV),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Pick a picture', style: HdTokens.title),
                  const SizedBox(height: 8),
                  Text(
                    fireTv
                        ? 'From Pictures and Download. Tip: apps such as "Send Files to TV" can copy pictures from a phone into Download.'
                        : 'From the Pictures and Download folders.',
                    style: HdTokens.bodySecondary,
                  ),
                  const SizedBox(height: 24),
                  Expanded(child: _body()),
                ],
              ),
            ),
            HdToast(controller: _toast),
          ],
        ),
      ),
    );
  }

  Widget _body() => switch (_state) {
    _PickerState.loading => const SizedBox.shrink(),
    _PickerState.denied => const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('HomeDeck needs permission to see your pictures', style: HdTokens.body),
        SizedBox(height: 24),
        IntrinsicWidth(child: FocusPill(label: 'Try again', focused: true)),
      ],
    ),
    _PickerState.empty => const Text(
      'No pictures found in Pictures or Download. Copy a picture to the TV (for example with a file-sending '
      'app), then try again.',
      style: HdTokens.body,
    ),
    _PickerState.ready => GridView.builder(
      controller: _scroll,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(HdTokens.rowInset),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: StoragePicker.columns,
        mainAxisSpacing: StoragePicker.gap,
        crossAxisSpacing: StoragePicker.gap,
        mainAxisExtent: StoragePicker.thumbHeight + 48,
      ),
      itemCount: _images.length,
      itemBuilder: (context, i) => _Thumb(image: _images[i], bytes: _thumb(_images[i]), focused: i == _focused),
    ),
  };
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.image, required this.bytes, required this.focused});

  final StorageImage image;
  final Future<Uint8List?> bytes;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedScale(
          scale: focused ? 1.05 : 1,
          duration: HdTokens.focusDuration,
          child: Container(
            height: StoragePicker.thumbHeight,
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(HdTokens.tileRadius),
              border: focused ? Border.all(color: HdTokens.focus, width: HdTokens.outlineWidth) : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(HdTokens.tileRadius),
              child: ColoredBox(
                color: HdTokens.tile,
                child: FutureBuilder<Uint8List?>(
                  future: bytes,
                  builder: (context, snapshot) {
                    final data = snapshot.data;
                    if (data == null) return const SizedBox.expand();
                    return ArtImage(
                      bytes: data,
                      cacheWidth: (StoragePicker.thumbWidth * MediaQuery.devicePixelRatioOf(context)).round(),
                      fit: BoxFit.cover,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(image.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HdTokens.secondary),
      ],
    );
  }
}
