import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:merge2048/ad_config.dart';
import 'package:merge2048/store_config.dart';

import '../tool/apply_store_config.dart' as tool;

void main() {
  String read(String path) => File(path).readAsStringSync();

  final config = tool.readConfig(read('lib/store_config.dart'));
  final plist = read('ios/Runner/Info.plist');
  final project = read('ios/Runner.xcodeproj/project.pbxproj');

  String? plistString(String key) =>
      RegExp('<key>$key</key>\\s*<string>([^<]*)</string>')
          .firstMatch(plist)
          ?.group(1);

  test('reads every constant the way Dart does', () {
    expect(config['displayName'], StoreConfig.displayName);
    expect(config['publicName'], StoreConfig.publicName);
    expect(config['studioName'], StoreConfig.studioName);
    expect(config['sellerName'], StoreConfig.sellerName);
    expect(config['contactEmail'], StoreConfig.contactEmail);
    expect(config['iosBundleId'], StoreConfig.iosBundleId);
    expect(config['removeAdsProductId'], StoreConfig.removeAdsProductId);
    expect(config['admobAppIdIos'], StoreConfig.admobAppIdIos);
    expect(config['admobAppIdAndroid'], StoreConfig.admobAppIdAndroid);
    expect(config['siteUrl'], StoreConfig.siteUrl);
    expect(config['privacyPolicyDate'], StoreConfig.privacyPolicyDate);
  });

  test('apply_store_config has been run', () {
    const hint = 'Run `dart run tool/apply_store_config.dart` in apps/merge2048';
    expect(
      read('ios/Flutter/Store.xcconfig'),
      tool.renderXcconfig(config),
      reason: hint,
    );
    expect(
      project,
      tool.withBundleId(project, StoreConfig.iosBundleId),
      reason: hint,
    );
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(
      manifest,
      tool.withAndroidAdMobId(manifest, StoreConfig.admobAppIdAndroid),
      reason: hint,
    );
    final site = tool.renderSite(config, (name) => read('store/pages/$name'));
    for (final MapEntry(key: path, value: html) in site.entries) {
      expect(read('store/site/$path'), html, reason: '$path: $hint');
    }
    expect(read(tool.siteLogo), read(tool.studioLogo), reason: hint);
  });

  test('bundle id and AdMob ids match the config', () {
    expect(StoreConfig.iosBundleId, 'com.cngproductions.merge2048');
    expect(StoreConfig.androidApplicationId, StoreConfig.iosBundleId);
    expect(plistString('CFBundleDisplayName'), r'$(APP_DISPLAY_NAME)');
    expect(plistString('GADApplicationIdentifier'), r'$(ADMOB_APP_ID)');
    expect(merge2048AdConfig.ios.appId, StoreConfig.admobAppIdIos);
    expect(merge2048AdConfig.android.appId, StoreConfig.admobAppIdAndroid);
  });

  test('privacy and support URLs point at /2048/', () {
    expect(privacyPolicyUrl, endsWith('/2048/privacy/'));
    expect(supportUrl, endsWith('/2048/support/'));
    expect(File('store/site/privacy/index.html').existsSync(), isTrue);
    expect(File('store/site/support/index.html').existsSync(), isTrue);
    expect(
      read('store/site/privacy/index.html'),
      contains(StoreConfig.publicName),
    );
  });
}
