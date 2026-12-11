import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:solitaire/ad_config.dart';

void main() {
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();
  final plist = File('ios/Runner/Info.plist').readAsStringSync();

  String? plistString(String key) => RegExp(
    '<key>$key</key>\\s*<string>([^<]*)</string>',
  ).firstMatch(plist)?.group(1);

  test('AndroidManifest.xml has the same app id as ad_config.dart', () {
    final match = RegExp(
      r'android:name="com\.google\.android\.gms\.ads\.APPLICATION_ID"\s+'
      r'android:value="([^"]+)"',
    ).firstMatch(manifest);
    expect(match, isNotNull, reason: 'the AdMob app id entry is missing');
    expect(
      match!.group(1),
      solitaireAdConfig.android.appId,
      reason:
          'Paste the Android app id into BOTH lib/ad_config.dart and '
          'android/app/src/main/AndroidManifest.xml',
    );
  });

  test('Info.plist / Store.xcconfig have the same app id as ad_config.dart', () {
    expect(plistString('GADApplicationIdentifier'), r'$(ADMOB_APP_ID)');
    final store = File('ios/Flutter/Store.xcconfig').readAsStringSync();
    final match = RegExp(r'^ADMOB_APP_ID = (.+)$', multiLine: true)
        .firstMatch(store);
    expect(
      match?.group(1)?.trim(),
      solitaireAdConfig.ios.appId,
      reason:
          'Paste the iOS app id into BOTH lib/ad_config.dart and '
          'ios/Flutter/Store.xcconfig (and lib/store_config.dart)',
    );
  });

  test('every id has the shape AdMob uses', () {
    final appId = RegExp(r'^ca-app-pub-\d{16}~\d{10}$');
    final unitId = RegExp(r'^ca-app-pub-\d{16}/\d{10}$');
    for (final ids in [solitaireAdConfig.android, solitaireAdConfig.ios]) {
      expect(ids.appId, matches(appId));
      for (final unit in [ids.banner, ids.interstitial, ids.rewarded]) {
        expect(unit, matches(unitId));
        expect(
          unit.split('/').first,
          ids.appId.split('~').first,
          reason: 'ad units belong to the same AdMob account as the app',
        );
      }
      expect(
        {ids.banner, ids.interstitial, ids.rewarded},
        hasLength(3),
        reason: 'each kind of ad needs its own ad unit',
      );
    }
    expect(solitaireAdConfig.android.appId, isNot(solitaireAdConfig.ios.appId));
  });

  test("for now, only Google's official test ids are used", () {
    expect(solitaireAdConfig.usesOnlyTestIds, isTrue);
    expect(solitaireAdConfig.android.all, AdUnitIds.googleTestAndroid.all);
    expect(solitaireAdConfig.ios.all, AdUnitIds.googleTestIos.all);
  });

  test('Info.plist explains tracking in plain words', () {
    final message = plistString('NSUserTrackingUsageDescription');
    expect(message, isNotNull);
    expect(message!.length, greaterThan(30));
    expect(message, contains('ads'));
  });

  test("Info.plist lists Google's SKAdNetwork ids", () {
    final ids = RegExp(
      r'<key>SKAdNetworkIdentifier</key>\s*<string>([a-z0-9]+\.skadnetwork)'
      r'</string>',
    ).allMatches(plist).map((m) => m.group(1)).toList();
    expect(ids.first, 'cstr6suwn9.skadnetwork', reason: "Google's own id");
    expect(ids.length, greaterThanOrEqualTo(50));
    expect(ids.toSet().length, ids.length, reason: 'no duplicates');
  });

  test('this is its own app with matching Android and iOS ids', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    final project = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    expect(gradle, contains('applicationId = "com.cngproductions.solitaire"'));
    expect(gradle, contains('namespace = "com.cngproductions.solitaire"'));
    expect(
      project,
      contains('PRODUCT_BUNDLE_IDENTIFIER = com.cngproductions.solitaire;'),
    );
    expect(
      File('lib/store_config.dart').readAsStringSync(),
      contains("iosBundleId = 'com.cngproductions.solitaire'"),
    );
    for (final text in [gradle, project, manifest, plist]) {
      expect(text.toLowerCase(), isNot(contains('sudoku')));
      expect(text.toLowerCase(), isNot(contains('minesweeper')));
      expect(text, isNot(contains('com.smallgames.blocks')));
      expect(text, isNot(contains('com.cngproductions.blocks')));
    }
  });
}
