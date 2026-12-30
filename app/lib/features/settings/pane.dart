import 'package:flutter/material.dart';

import '../../ui/hd_tokens.dart';

/// One entry in a settings section's right-hand pane. Sections describe their pane as a list of these;
/// [SettingsScreen] draws them and moves the highlight between the focusable ones.
sealed class PaneItem {
  const PaneItem();

  /// Can the highlight stop here?
  bool get focusable;
}

/// Read-only text (status lines, steps, credits).
class PaneText extends PaneItem {
  const PaneText(this.text, {this.style = HdTokens.bodySecondary, this.top = 0, this.leading});

  final String text;
  final TextStyle style;
  final double top;

  /// A small marker before the text, such as the green or amber status dot.
  final Widget? leading;

  @override
  bool get focusable => false;
}

/// A focusable row: a label, an optional value on the right ("On", "40%", "°C") and an optional line
/// under it. A disabled row is greyed out, shows its [reason] and is skipped by Up / Down.
class PaneRow extends PaneItem {
  const PaneRow(
    this.label, {
    this.value,
    this.detail,
    this.enabled = true,
    this.reason,
    this.leading,
    this.onOk,
    this.onLeft,
    this.onRight,
    this.below,
  });

  /// "On" / "Off" switch row; OK flips it.
  factory PaneRow.toggle(
    String label, {
    required bool on,
    required ValueChanged<bool> onChanged,
    String? detail,
    bool enabled = true,
    String? reason,
  }) => PaneRow(
    label,
    value: on ? 'On' : 'Off',
    detail: detail,
    enabled: enabled,
    reason: reason,
    onOk: () => onChanged(!on),
  );

  final String label;
  final String? value;
  final String? detail;
  final bool enabled;
  final String? reason;
  final Widget? leading;
  final VoidCallback? onOk;

  /// Left / Right inside the row (sliders, choices). Null: Left goes back to the section list.
  final VoidCallback? onLeft;
  final VoidCallback? onRight;

  /// Extra content under the row, drawn knowing whether the row is highlighted (the dim slider track).
  final Widget Function(bool focused)? below;

  @override
  bool get focusable => enabled;
}

/// One choice in a [PaneChoices] strip.
class PaneChoice {
  const PaneChoice({required this.label, required this.preview, this.selected = false});

  final String label;
  final Widget preview;
  final bool selected;
}

/// A sideways strip of preview tiles (built-in wallpapers). Left / Right move, OK picks.
class PaneChoices extends PaneItem {
  const PaneChoices(this.label, {required this.choices, required this.onPick});

  final String label;
  final List<PaneChoice> choices;
  final ValueChanged<int> onPick;

  int get selectedIndex => choices.indexWhere((c) => c.selected).clamp(0, choices.length - 1);

  @override
  bool get focusable => choices.isNotEmpty;
}

/// Draws a [PaneRow]: white filled pill with dark text when highlighted, like every list in HomeDeck.
class PaneRowView extends StatelessWidget {
  const PaneRowView({super.key, required this.row, required this.focused});

  final PaneRow row;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final highlighted = focused && row.enabled;
    final colour = !row.enabled
        ? HdTokens.textDisabled
        : highlighted
        ? HdTokens.background
        : HdTokens.textPrimary;
    final secondary = highlighted ? HdTokens.background.withValues(alpha: 0.75) : HdTokens.textSecondary;
    final value = row.value;
    final on = value == 'On';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: HdTokens.settingsRowHeight),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          decoration: BoxDecoration(
            color: highlighted ? HdTokens.focus : null,
            borderRadius: BorderRadius.circular(HdTokens.pillRadius),
          ),
          child: Row(
            children: [
              if (row.leading case final leading?) ...[leading, const SizedBox(width: 20)],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HdTokens.menuItem.copyWith(color: colour),
                    ),
                    if (row.detail case final detail?)
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: HdTokens.secondary.copyWith(color: secondary),
                      ),
                    if (!row.enabled && row.reason != null) Text(row.reason!, style: HdTokens.secondary),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 24),
                if (on || value == 'Off')
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: on && row.enabled ? HdTokens.accent : HdTokens.textDisabled,
                        shape: BoxShape.circle,
                      ),
                      child: const SizedBox.square(dimension: 14),
                    ),
                  ),
                Text(value, style: HdTokens.menuItem.copyWith(color: colour)),
              ],
            ],
          ),
        ),
        if (row.below case final below?) below(highlighted),
      ],
    );
  }
}

/// Draws a [PaneChoices] strip; [focusedChoice] is the highlighted tile, or null when the strip is not
/// highlighted. Scrolls sideways to keep the highlighted tile in view.
class PaneChoicesView extends StatefulWidget {
  const PaneChoicesView({super.key, required this.item, required this.focusedChoice});

  static const previewWidth = 240.0;
  static const previewHeight = 135.0;
  static const gap = 24.0;

  final PaneChoices item;
  final int? focusedChoice;

  @override
  State<PaneChoicesView> createState() => _PaneChoicesViewState();
}

class _PaneChoicesViewState extends State<PaneChoicesView> {
  final _controller = ScrollController();

  @override
  void didUpdateWidget(PaneChoicesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.focusedChoice;
    if (target == null || target == oldWidget.focusedChoice) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_controller.hasClients) return;
      final position = _controller.position;
      final start = target * (PaneChoicesView.previewWidth + PaneChoicesView.gap);
      final end = start + PaneChoicesView.previewWidth + 2 * HdTokens.rowInset;
      var offset = position.pixels;
      if (start < offset) offset = start;
      if (end > offset + position.viewportDimension) offset = end - position.viewportDimension;
      _controller.jumpTo(offset.clamp(position.minScrollExtent, position.maxScrollExtent));
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 8),
          child: Text(item.label, style: HdTokens.menuItem),
        ),
        SizedBox(
          height: PaneChoicesView.previewHeight + 2 * HdTokens.rowInset + 56,
          child: ListView.separated(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(HdTokens.rowInset),
            itemCount: item.choices.length,
            separatorBuilder: (_, _) => const SizedBox(width: PaneChoicesView.gap),
            itemBuilder: (context, i) => _ChoiceTile(choice: item.choices[i], focused: widget.focusedChoice == i),
          ),
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({required this.choice, required this.focused});

  final PaneChoice choice;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: PaneChoicesView.previewWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedScale(
            scale: focused ? 1.06 : 1,
            duration: HdTokens.focusDuration,
            curve: HdTokens.focusCurve,
            child: Container(
              width: PaneChoicesView.previewWidth,
              height: PaneChoicesView.previewHeight,
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(HdTokens.tileRadius),
                border: focused ? Border.all(color: HdTokens.focus, width: HdTokens.outlineWidth) : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(HdTokens.tileRadius),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    choice.preview,
                    if (choice.selected)
                      const Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: EdgeInsets.all(10),
                          child: DecoratedBox(
                            decoration: BoxDecoration(color: HdTokens.accent, shape: BoxShape.circle),
                            child: Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.check, size: 24, color: HdTokens.textPrimary),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            choice.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: HdTokens.secondary.copyWith(color: focused ? HdTokens.textPrimary : HdTokens.textSecondary),
          ),
        ],
      ),
    );
  }
}
