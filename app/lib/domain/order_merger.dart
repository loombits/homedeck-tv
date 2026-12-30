import 'app_entry.dart';
import 'layout_state.dart';

/// Joins the saved layout with the apps that are installed right now.
abstract final class OrderMerger {
  /// Keeps the saved order; drops packages that are no longer installed (from dock, grid and hidden);
  /// keeps a package only in the first list it appears in (dock, then grid, then hidden); trims the dock
  /// to [LayoutState.maxDock]; appends newly installed apps to the end of the grid, alphabetically by
  /// label among themselves; never lists [selfPackage].
  static LayoutState merge(LayoutState saved, List<AppEntry> installed, {required String selfPackage}) {
    final available = {
      for (final app in installed)
        if (app.packageName != selfPackage) app.packageName: app,
    };
    final placed = <String>{};

    List<String> keep(List<String> list, [int? limit]) {
      final kept = <String>[];
      for (final package in list) {
        if (limit != null && kept.length >= limit) break;
        if (available.containsKey(package) && placed.add(package)) kept.add(package);
      }
      return kept;
    }

    final dock = keep(saved.dock, LayoutState.maxDock);
    final order = keep(saved.order);
    final hidden = keep(saved.hidden);
    final added = available.values.where((app) => !placed.contains(app.packageName)).toList()
      ..sort((a, b) {
        final byLabel = a.label.toLowerCase().compareTo(b.label.toLowerCase());
        return byLabel != 0 ? byLabel : a.packageName.compareTo(b.packageName);
      });

    return LayoutState(dock: dock, order: [...order, for (final app in added) app.packageName], hidden: hidden);
  }
}
