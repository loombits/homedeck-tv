/// The kind of TV HomeDeck runs on, from the `deviceType` channel call.
enum DeviceType {
  shield('NVIDIA Shield'),
  fireTv('Fire TV'),
  other('Android TV');

  const DeviceType(this.displayName);

  final String displayName;

  static DeviceType fromChannel(Object? value) => switch (value) {
    'shield' => shield,
    'firetv' => fireTv,
    _ => other,
  };
}
