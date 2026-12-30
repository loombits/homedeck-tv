import 'package:flutter/widgets.dart';

import '../../ui/hd_tokens.dart';

/// Scrolls [controller] the least amount needed so the content range [start]..[end] (plus [leading] /
/// [trailing] room for the focus scale and outline) is fully visible. Jumps instead of animating while
/// an arrow key is held, so the highlight never falls behind.
void revealRange(
  ScrollController controller,
  double start,
  double end, {
  required bool instant,
  double leading = HdTokens.rowInset,
  double trailing = HdTokens.rowInset,
}) {
  if (!controller.hasClients) return;
  final position = controller.position;
  var target = position.pixels;
  if (start - leading < target) {
    target = start - leading;
  } else if (end + trailing > target + position.viewportDimension) {
    target = end + trailing - position.viewportDimension;
  }
  target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
  if ((target - position.pixels).abs() < 0.5) return;
  if (instant) {
    controller.jumpTo(target);
  } else {
    controller.animateTo(target, duration: HdTokens.focusDuration, curve: HdTokens.focusCurve);
  }
}
