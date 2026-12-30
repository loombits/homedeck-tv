import 'package:flutter/widgets.dart';

import 'hd_tokens.dart';

/// Lays the app out on a canvas 1080 design px tall (1920 wide on a 16:9 TV) and scales it to the real
/// screen, so every widget can use the design px numbers from [HdTokens] directly. This is the plan's
/// `u = height / 1080` applied once at the root instead of in every widget.
class TvCanvas extends StatelessWidget {
  const TvCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    if (size.isEmpty) return const SizedBox.shrink();
    final u = size.height / HdTokens.designHeight;
    final canvas = Size(size.width / u, HdTokens.designHeight);
    return FittedBox(
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(
        size: canvas,
        child: MediaQuery(
          data: media.copyWith(
            size: canvas,
            devicePixelRatio: media.devicePixelRatio * u,
            padding: EdgeInsets.zero,
            viewPadding: EdgeInsets.zero,
            viewInsets: EdgeInsets.zero,
            // Text sits in fixed-size tiles and rows; allow a little system scaling, not unlimited.
            textScaler: media.textScaler.clamp(maxScaleFactor: 1.3),
          ),
          child: child,
        ),
      ),
    );
  }
}
