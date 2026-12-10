import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

void main() {
  (int, int) pngSize(String path) {
    final bytes = File(path).readAsBytesSync();
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    return (data.getUint32(16), data.getUint32(20));
  }

  test('the app icon is the warship master, not a tiny placeholder', () {
    const store = 'store/icon-1024.png';
    const ios =
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png';
    expect(pngSize(store), (1024, 1024));
    expect(pngSize(ios), (1024, 1024));
    // The Flutter-rendered destroyer is a real picture, not a flat stub.
    expect(File(store).lengthSync(), greaterThan(80000));
    expect(File(ios).lengthSync(), greaterThan(80000));
    expect(File(store).readAsBytesSync()[0], 0x89);
  });
}
