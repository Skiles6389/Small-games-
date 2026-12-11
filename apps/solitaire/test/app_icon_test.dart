import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('store master icon exists', () {
    expect(File('store/icon-1024.png').existsSync(), isTrue);
  });

  test('iOS 1024 icon exists', () {
    expect(
      File(
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
      ).existsSync(),
      isTrue,
    );
  });

  test('Android launcher icon exists', () {
    expect(
      File('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png').existsSync(),
      isTrue,
    );
  });

  test('web icons exist', () {
    expect(File('web/favicon.png').existsSync(), isTrue);
    expect(File('web/icons/Icon-512.png').existsSync(), isTrue);
  });
}
