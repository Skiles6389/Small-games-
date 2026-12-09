import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:minesweeper/branding.dart';

/// The game's name is set in `lib/branding.dart`. Phones and browsers read
/// it from four other files, which `tool/apply_branding.dart` fills in.
/// These tests fail if a rename forgot that step.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('the working title', () {
    expect(gameFullTitle, '$gameTitle: $gameSubtitle');
    expect(gameTitle, isNotEmpty);
    expect(gameSubtitle, isNotEmpty);
  });

  test('Android shows the name under the icon', () {
    expect(
      read('android/app/src/main/AndroidManifest.xml'),
      contains('android:label="$gameTitle"'),
    );
  });

  test('iOS shows the name under the icon', () {
    final match = RegExp(
      r'<key>CFBundleDisplayName</key>\s*<string>([^<]*)</string>',
    ).firstMatch(read('ios/Runner/Info.plist'));
    expect(match?.group(1), r'$(APP_DISPLAY_NAME)');
    expect(
      read('ios/Flutter/Store.xcconfig'),
      contains('APP_DISPLAY_NAME = $gameTitle'),
    );
  });

  test('the web page and its loading screen use the name', () {
    final html = read('web/index.html');
    expect(html, contains('<title>$gameFullTitle</title>'));
    expect(html, contains('content="$gameTitle"'));
    expect(html, contains('Loading $gameTitle…'));
    expect(html, contains('content="$gameDescription"'));
  });

  test('the web manifest (home-screen name) uses the name', () {
    final manifest = read('web/manifest.json');
    expect(manifest, contains('"name": "$gameFullTitle"'));
    expect(manifest, contains('"short_name": "$gameTitle"'));
    expect(manifest, contains('"description": "$gameDescription"'));
  });

  test('nothing borrows a name from the board game it nods to', () {
    // The theme is naval; the names and art are our own.
    final texts = [
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.dart'))
          entity.readAsStringSync(),
      read('web/index.html'),
      read('web/manifest.json'),
    ].join('\n').toLowerCase();
    expect(texts, isNot(contains('battleship')));
    expect(texts, isNot(contains('hasbro')));
  });

  test('the web page still has its base-href placeholder', () {
    // The Pages deploy replaces it with "/<repo>/minesweeper/".
    expect(
      read('web/index.html'),
      contains(r'<base href="$FLUTTER_BASE_HREF">'),
    );
    final manifest = read('web/manifest.json');
    expect(manifest, contains('"start_url": "."'));
    expect(manifest, contains('"scope": "."'));
  });
}
