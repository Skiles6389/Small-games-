import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Gem Merge must not ship another game's icon.
void main() {
  String sha256(String path) {
    final result = Process.runSync('sha256sum', [path]);
    expect(result.exitCode, 0, reason: path);
    return (result.stdout as String).split(' ').first;
  }

  test('web / iOS / Android icons are not copies of the other games', () {
    const pairs = [
      (
        'web/icons/Icon-512.png',
        '../blocks/web/icons/Icon-512.png',
      ),
      (
        'web/favicon.png',
        '../minesweeper/web/favicon.png',
      ),
      (
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
        '../sudoku/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
      ),
      (
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
        '../blocks/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
      ),
    ];
    for (final (ours, theirs) in pairs) {
      expect(File(ours).existsSync(), isTrue, reason: ours);
      expect(File(theirs).existsSync(), isTrue, reason: theirs);
      expect(
        sha256(ours),
        isNot(sha256(theirs)),
        reason: '$ours must not match $theirs',
      );
    }
  });

  test('store/icon-1024.png exists for App Store Connect', () {
    final file = File('store/icon-1024.png');
    expect(file.existsSync(), isTrue);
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
