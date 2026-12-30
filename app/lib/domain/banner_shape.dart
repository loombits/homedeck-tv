import 'dart:typed_data';

/// Decides whether an app picture is a wide TV banner (fills a tile) or an icon (centred on a plain tile).
abstract final class BannerShape {
  /// Width / height of at least 1.5 counts as wide. A zero or negative height is never wide.
  static bool isWide(num width, num height) => height > 0 && width / height >= 1.5;

  /// Reads the size from a PNG header (IHDR) without decoding the picture. False if the bytes are not a PNG.
  static bool isWidePng(Uint8List png) {
    const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    if (png.length < 24) return false;
    for (var i = 0; i < signature.length; i++) {
      if (png[i] != signature[i]) return false;
    }
    final header = ByteData.sublistView(png, 16, 24);
    return isWide(header.getUint32(0), header.getUint32(4));
  }
}
