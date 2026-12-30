import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/apps_repository.dart';
import '../../data/providers.dart';
import '../../domain/app_entry.dart';
import '../../ui/hd_tokens.dart';
import 'app_tile.dart';

/// The area above the dock, over the weather sky: the highlighted app's small banner (only when it has
/// one) and its name, at the bottom-left. With [app] null it shows "Settings" (name only).
class TopShelf extends ConsumerWidget {
  const TopShelf({super.key, this.app});

  final AppEntry? app;

  /// Unchanged from 1.0 so the dock and grid keep their places.
  static const height = HdTokens.bannerHeight + 12 + 58;

  /// The small banner: 256 x 144 (16:9), 18 px above the name.
  static const bannerWidth = 256.0;
  static const bannerHeight = 144.0;
  static const bannerGap = 18.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = this.app;
    final art = app == null ? null : ref.watch(tileArtProvider(app)).value;
    return ShelfView(name: app?.label ?? 'Settings', art: art);
  }
}

/// Visual part of [TopShelf], free of providers so it can be previewed.
class ShelfView extends StatelessWidget {
  const ShelfView({super.key, required this.name, required this.art});

  final String name;

  /// The app's artwork; only a wide one (a TV banner) is shown. Square icons show the name alone.
  final TileArt? art;

  static final _nameStyle = HdTokens.shelfName.copyWith(
    height: 1.1,
    shadows: const [Shadow(color: Color(0x8C000000), blurRadius: 16, offset: Offset(0, 2))],
  );

  @override
  Widget build(BuildContext context) {
    final art = this.art;
    return RepaintBoundary(
      child: SizedBox(
        width: HdTokens.bannerWidth,
        height: TopShelf.height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (art != null && art.wide) ...[
              DecoratedBox(
                key: const ValueKey('shelf-banner'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 36, offset: Offset(0, 14))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: TopShelf.bannerWidth,
                    height: TopShelf.bannerHeight,
                    child: ArtImage(
                      bytes: art.bytes,
                      cacheWidth: (TopShelf.bannerWidth * MediaQuery.devicePixelRatioOf(context)).round(),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: TopShelf.bannerGap),
            ],
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _nameStyle),
          ],
        ),
      ),
    );
  }
}
