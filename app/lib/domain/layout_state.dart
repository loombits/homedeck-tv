/// Where every app sits on the home screen: the favourites dock, the grid order and the hidden list.
/// Immutable; every change returns a new value. A package appears in at most one list.
class LayoutState {
  LayoutState({List<String> dock = const [], List<String> order = const [], List<String> hidden = const []})
    : dock = List.unmodifiable(dock),
      order = List.unmodifiable(order),
      hidden = List.unmodifiable(hidden);

  static const maxDock = 8;
  static const schema = 1;

  final List<String> dock;
  final List<String> order;
  final List<String> hidden;

  bool get isDockFull => dock.length >= maxDock;

  /// Adds [package] to the end of the dock. No change when the dock is full or it is already there.
  LayoutState pin(String package) {
    if (isDockFull || dock.contains(package)) return this;
    return LayoutState(dock: [...dock, package], order: _without(order, package), hidden: _without(hidden, package));
  }

  /// Moves [package] out of the dock to the end of the grid.
  LayoutState unpin(String package) {
    if (!dock.contains(package)) return this;
    return LayoutState(dock: _without(dock, package), order: [..._without(order, package), package], hidden: hidden);
  }

  /// Takes [package] off the home screen and adds it to the hidden list.
  LayoutState hide(String package) => LayoutState(
    dock: _without(dock, package),
    order: _without(order, package),
    hidden: [..._without(hidden, package), package],
  );

  /// Puts a hidden [package] back at the end of the grid.
  LayoutState unhide(String package) {
    if (!hidden.contains(package)) return this;
    return LayoutState(dock: dock, order: [..._without(order, package), package], hidden: _without(hidden, package));
  }

  LayoutState copyWith({List<String>? dock, List<String>? order}) =>
      LayoutState(dock: dock ?? this.dock, order: order ?? this.order, hidden: hidden);

  Map<String, Object> toJson() => {'schema': schema, 'dockPackages': dock, 'order': order, 'hidden': hidden};

  /// Tolerant read: a newer schema gives null (caller uses defaults); a missing or wrong-typed list is empty.
  static LayoutState? fromJson(Map<String, Object?> json) {
    final version = json['schema'];
    if (version is! int || version > schema) return null;
    return LayoutState(
      dock: _strings(json['dockPackages']),
      order: _strings(json['order']),
      hidden: _strings(json['hidden']),
    );
  }

  static List<String> _strings(Object? value) => value is List ? value.whereType<String>().toList() : const [];

  static List<String> _without(List<String> list, String package) => [
    for (final p in list)
      if (p != package) p,
  ];

  @override
  bool operator ==(Object other) =>
      other is LayoutState && _same(other.dock, dock) && _same(other.order, order) && _same(other.hidden, hidden);

  @override
  int get hashCode => Object.hash(Object.hashAll(dock), Object.hashAll(order), Object.hashAll(hidden));

  static bool _same(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() => 'LayoutState(dock: $dock, order: $order, hidden: $hidden)';
}
