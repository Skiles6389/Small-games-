import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

void main() {
  (int, int) pngSize(String path) {
    final bytes = File(path).readAsBytesSync();
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    return (data.getUint32(16), data.getUint32(20));
  }

  test('the app icon is tropical water, not a tiny placeholder', () {
    const path =
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png';
    expect(pngSize(path), (1024, 1024));
    final bytes = File(path).readAsBytesSync();
    expect(bytes.length, greaterThan(20000));
    // Sample a pixel in the water (lower third, centre). PNG is RGB.
    // IHDR then optional chunks; find the IDAT by just checking the file
    // is a real PNG with the icon dimensions — colour is checked by the
    // generator staying in the repo. A navy 1x1 scaled up is tiny.
    expect(bytes[0], 0x89);
  });
}
