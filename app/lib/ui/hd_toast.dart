import 'dart:async';

import 'package:flutter/widgets.dart';

import 'hd_tokens.dart';

/// Holds the current short message; each [show] replaces the last and clears itself after 4 seconds.
class ToastController extends ValueNotifier<String?> {
  ToastController() : super(null);

  Timer? _timer;

  void show(String message) {
    _timer?.cancel();
    value = message;
    _timer = Timer(HdTokens.toastDuration, () => value = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Bottom-centre rounded pill showing the [ToastController] message, with a 200 ms fade.
class HdToast extends StatelessWidget {
  const HdToast({super.key, required this.controller, this.bottom = HdTokens.marginV * 2});

  final ToastController controller;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: HdTokens.marginH,
      right: HdTokens.marginH,
      bottom: bottom,
      child: ValueListenableBuilder<String?>(
        valueListenable: controller,
        builder: (context, message, _) => AnimatedOpacity(
          opacity: message == null ? 0 : 1,
          duration: HdTokens.fadeDuration,
          child: Center(child: message == null ? const SizedBox.shrink() : HdPill(text: message)),
        ),
      ),
    );
  }
}

/// The fully rounded message pill used by toasts and the Move mode hint.
class HdPill extends StatelessWidget {
  const HdPill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const ShapeDecoration(color: HdTokens.panel, shape: StadiumBorder()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
        child: Text(text, textAlign: TextAlign.center, style: HdTokens.body),
      ),
    );
  }
}
