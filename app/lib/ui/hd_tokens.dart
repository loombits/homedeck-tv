import 'package:flutter/widgets.dart';

/// HomeDeck's design values (design/design-guidelines.md). Every size is in 1920x1080 design px;
/// [TvCanvas] scales the whole app so these numbers can be used as they are.
abstract final class HdTokens {
  // Colours.
  static const background = Color(0xFF0B0D10);
  static const tile = Color(0xFF1C1F24);
  static const panel = Color(0xEB16191E); // 92% opacity
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFB8BDC6);
  static const textDisabled = Color(0xFF6B717B);
  static const focus = Color(0xFFFFFFFF);
  static const accent = Color(0xFF4C8DFF);
  static const glowFallback = Color(0xFF5A6B85);
  static const errorText = Color(0xFFFF8A80);
  static const unfocusedOverlay = Color(0x26000000); // flat black 15% over unfocused tiles
  static const menuBarrier = Color(0x99000000); // flat black 60% behind the options menu
  /// Soft dark backing for the clock corner and TV settings button, so white text stays readable
  /// (4.5:1 or better) over the brightest cloud or sky: flat black 55%, edges softened by [cornerShadow].
  static const cornerScrim = Color(0x8C000000);
  static const cornerShadow = [BoxShadow(color: Color(0x66000000), blurRadius: 24, spreadRadius: 4)];

  // Canvas and safe margins (5% overscan).
  static const designWidth = 1920.0;
  static const designHeight = 1080.0;
  static const marginH = 96.0;
  static const marginV = 54.0;
  static const safeWidth = designWidth - 2 * marginH;

  /// Room at row ends and above/below rows for a focused tile scaled to 1.1 plus its outline.
  static const rowInset = 24.0;

  // Tiles. 304x171 (16:9) so five grid columns plus [rowInset] at both ends fit the 1728 px safe width.
  static const tileWidth = 304.0;
  static const tileHeight = 171.0;
  static const tileGap = 32.0;
  static const gridColumns = 5;
  static const tileIcon = 96.0;
  static const focusScale = 1.10;
  static const outlineWidth = 4.0;
  static const outlineGap = 3.0;

  // Home layout.
  static const contentLeft = marginH + rowInset;
  static const bannerWidth = 960.0;
  static const bannerHeight = 540.0;

  // Panels.
  static const menuWidth = 640.0;
  static const settingsListWidth = 560.0;
  static const settingsRowHeight = 72.0;

  // Corner radii.
  static const tileRadius = 16.0;
  static const panelRadius = 24.0;
  static const pillRadius = 14.0;

  // Motion (Fire TV Stick 4K budget).
  static const focusDuration = Duration(milliseconds: 150);
  static const gridSlideDuration = Duration(milliseconds: 250);
  static const fadeDuration = Duration(milliseconds: 200);
  static const toastDuration = Duration(seconds: 4);
  static const longPress = Duration(milliseconds: 600);
  static const focusCurve = Curves.easeOut;
  static const slideCurve = Curves.easeOutCubic;

  // Type (nothing smaller than 24).
  static const clock = TextStyle(
    fontSize: 56,
    fontWeight: FontWeight.w600,
    color: textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const shelfName = TextStyle(fontSize: 48, fontWeight: FontWeight.w600, color: textPrimary);
  static const title = TextStyle(fontSize: 40, fontWeight: FontWeight.w600, color: textPrimary);
  static const menuItem = TextStyle(fontSize: 30, fontWeight: FontWeight.w500, color: textPrimary);
  static const body = TextStyle(fontSize: 28, fontWeight: FontWeight.w400, color: textPrimary);
  static const bodySecondary = TextStyle(fontSize: 28, fontWeight: FontWeight.w400, color: textSecondary);
  static const tileLabel = TextStyle(fontSize: 26, fontWeight: FontWeight.w500, color: textPrimary);
  static const secondary = TextStyle(fontSize: 24, fontWeight: FontWeight.w400, color: textSecondary);
}
