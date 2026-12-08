import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:sudoku/ad_config.dart';

/// The ad ids live in `lib/ad_config.dart` (and the two app ids in
/// `lib/store_config.dart`), but Android and iOS also need the app id in
/// their own files. These tests make sure they all agree.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();
  final plist = File('ios/Runner/Info.plist').readAsStringSync();

  String? plistString(String key) =>
      RegExp('<key>$key</key>\\s*<string>([^<]*)</string>')
          .firstMatch(plist)
          ?.group(1);

  test('AndroidManifest.xml has the same app id as ad_config.dart', () {
    final match = RegExp(
      r'android:name="com\.google\.android\.gms\.ads\.APPLICATION_ID"\s+'
      r'android:value="([^"]+)"',
    ).firstMatch(manifest);
    expect(match, isNotNull, reason: 'the AdMob app id entry is missing');
    expect(
      match!.group(1),
      sudokuAdConfig.android.appId,
      reason:
          'Put the Android app id in lib/store_config.dart and run '
          '`dart run tool/apply_store_config.dart`',
    );
  });

  test('iOS gets the same app id as ad_config.dart', () {
    // Info.plist takes it from Flutter/Store.xcconfig, which
    // tool/apply_store_config.dart writes.
    expect(plistString('GADApplicationIdentifier'), r'$(ADMOB_APP_ID)');
    final written = RegExp(
      r'^ADMOB_APP_ID = (.+)$',
      multiLine: true,
    ).firstMatch(File('ios/Flutter/Store.xcconfig').readAsStringSync());
    expect(
      written?.group(1),
      sudokuAdConfig.ios.appId,
      reason:
          'Put the iOS app id in lib/store_config.dart and run '
          '`dart run tool/apply_store_config.dart`',
    );
  });

  test('every id has the shape AdMob uses', () {
    final appId = RegExp(r'^ca-app-pub-\d{16}~\d{10}$');
    final unitId = RegExp(r'^ca-app-pub-\d{16}/\d{10}$');
    for (final ids in [sudokuAdConfig.android, sudokuAdConfig.ios]) {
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
    expect(sudokuAdConfig.android.appId, isNot(sudokuAdConfig.ios.appId));
  });

  test("for now, only Google's official test ids are used", () {
    // Delete this test when the real ids go in. Until then it guards
    // against a half-replaced config.
    expect(sudokuAdConfig.usesOnlyTestIds, isTrue);
    expect(sudokuAdConfig.android.all, AdUnitIds.googleTestAndroid.all);
    expect(sudokuAdConfig.ios.all, AdUnitIds.googleTestIos.all);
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
}
