import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/banner_shape.dart';

/// The first 24 bytes of a PNG: signature, IHDR length and type, width, height.
Uint8List pngHeader(int width, int height) {
  final bytes = ByteData(24);
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52];
  for (var i = 0; i < signature.length; i++) {
    bytes.setUint8(i, signature[i]);
  }
  bytes
    ..setUint32(16, width)
    ..setUint32(20, height);
  return bytes.buffer.asUint8List();
}

void main() {
  test('16:9 is wide', () => expect(BannerShape.isWide(1920, 1080), isTrue));
  test('exactly 1.5 is wide', () => expect(BannerShape.isWide(300, 200), isTrue));
  test('1:1 is not wide', () => expect(BannerShape.isWide(192, 192), isFalse));
  test('zero height is safe and not wide', () => expect(BannerShape.isWide(640, 0), isFalse));

  test('reads the size from a PNG header', () {
    expect(BannerShape.isWidePng(pngHeader(640, 360)), isTrue);
    expect(BannerShape.isWidePng(pngHeader(192, 192)), isFalse);
  });

  test('bytes that are not a PNG are not wide', () {
    expect(BannerShape.isWidePng(Uint8List(24)), isFalse);
    expect(BannerShape.isWidePng(Uint8List(3)), isFalse);
  });
}
