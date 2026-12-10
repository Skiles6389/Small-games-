import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Block Drop must not ship Minefield's radar-mine icon (copied at scaffold).
void main() {
  String sha256(String path) {
    final result = Process.runSync('sha256sum', [path]);
    expect(result.exitCode, 0, reason: path);
    return (result.stdout as String).split(' ').first;
  }

  test('web / iOS / Android icons are not Minefield copies', () {
    const pairs = [
      (
        'web/icons/Icon-512.png',
        '../minesweeper/web/icons/Icon-512.png',
      ),
      (
        'web/favicon.png',
        '../minesweeper/web/favicon.png',
      ),
      (
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
        '../minesweeper/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
      ),
      (
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
        '../minesweeper/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
      ),
    ];
    for (final (ours, theirs) in pairs) {
      expect(File(ours).existsSync(), isTrue, reason: ours);
      expect(File(theirs).existsSync(), isTrue, reason: theirs);
      expect(
        sha256(ours),
        isNot(sha256(theirs)),
        reason: '$ours must not match Minefield $theirs',
      );
    }
  });

  test('store/icon-1024.png exists for App Store Connect', () {
    final file = File('store/icon-1024.png');
    expect(file.existsSync(), isTrue);
    // PNG signature.
    expect(file.readAsBytesSync().sublist(0, 8), [
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
    ]);
  });
}
