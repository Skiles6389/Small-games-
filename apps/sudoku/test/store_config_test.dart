import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/ad_config.dart';
import 'package:sudoku/app.dart';
import 'package:sudoku/store_config.dart';

import '../tool/apply_store_config.dart' as tool;

import 'sudoku_services.dart';

/// Who publishes the game is set in `lib/store_config.dart`. Xcode,
/// Android and the web pages read it from other files, which
/// `tool/apply_store_config.dart` writes. These tests fail if a change
/// forgot that step, or if something Apple checks for has gone missing.
void main() {
  String read(String path) => File(path).readAsStringSync();

  final config = tool.readConfig(read('lib/store_config.dart'));
  final plist = read('ios/Runner/Info.plist');
  final project = read('ios/Runner.xcodeproj/project.pbxproj');

  /// The width and height of a PNG file, read from its header.
  (int, int) pngSize(String path) {
    final bytes = File(path).readAsBytesSync();
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits, reason: path);
    final data = bytes.buffer.asByteData();
    return (data.getUint32(16), data.getUint32(20));
  }

  String? plistString(String key) =>
      RegExp('<key>$key</key>\\s*<string>([^<]*)</string>')
          .firstMatch(plist)
          ?.group(1);

  group('the tool', () {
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

    test('has been run since lib/store_config.dart last changed', () {
      const hint = 'Run `dart run tool/apply_store_config.dart` in apps/sudoku';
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
      expect(site.keys, [
        'index.html',
        'privacy/index.html',
        'support/index.html',
      ]);
      for (final MapEntry(key: path, value: html) in site.entries) {
        expect(read('store/site/$path'), html, reason: '$path: $hint');
      }
      // The studio's logo on the pages is game_core's own.
      expect(read(tool.siteLogo), read(tool.studioLogo), reason: hint);
    });

    test('a page that asks for something the config does not have is an '
        'error, not a blank', () {
      expect(
        () => tool.renderPage(
          '<p>{{nobodyHome}}</p>',
          config,
          style: '',
          header: '',
          footer: '',
        ),
        throwsStateError,
      );
      expect(
        tool.renderPage(
          '<p>{{studioName}}</p>',
          {'studioName': 'Fish & <Chips>'},
          style: '',
          header: '',
          footer: '',
        ),
        '<p>Fish &amp; &lt;Chips&gt;</p>',
      );
    });
  });

  group('the iPhone app', () {
    test('is ${StoreConfig.iosBundleId}, version 1.0.0, build 1', () {
      expect(StoreConfig.iosBundleId, 'com.cngproductions.sudoku');
      final ids = RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);')
          .allMatches(project)
          .map((m) => m.group(1))
          .toSet();
      expect(ids, {
        StoreConfig.iosBundleId,
        '${StoreConfig.iosBundleId}.RunnerTests',
      });
      expect(read('pubspec.yaml'), contains('\nversion: 1.0.0+1\n'));
      // The version and build shown by the App Store come from there.
      expect(
        plistString('CFBundleShortVersionString'),
        r'$(FLUTTER_BUILD_NAME)',
      );
      expect(plistString('CFBundleVersion'), r'$(FLUTTER_BUILD_NUMBER)');
    });

    test('takes its name and AdMob id from the config', () {
      expect(plistString('CFBundleDisplayName'), r'$(APP_DISPLAY_NAME)');
      expect(plistString('GADApplicationIdentifier'), r'$(ADMOB_APP_ID)');
      final xcconfig = read('ios/Flutter/Store.xcconfig');
      expect(
        xcconfig,
        contains('APP_DISPLAY_NAME = ${StoreConfig.displayName}\n'),
      );
      expect(
        xcconfig,
        contains('ADMOB_APP_ID = ${StoreConfig.admobAppIdIos}\n'),
      );
      // Both kinds of build read that file.
      for (final name in ['Debug', 'Release']) {
        expect(
          read('ios/Flutter/$name.xcconfig'),
          contains('#include "Store.xcconfig"'),
        );
      }
      // The same id the ads code uses.
      expect(sudokuAdConfig.ios.appId, StoreConfig.admobAppIdIos);
      expect(sudokuAdConfig.android.appId, StoreConfig.admobAppIdAndroid);
    });

    test('the name under the icon is short enough not to be cut off', () {
      expect(StoreConfig.displayName.length, lessThanOrEqualTo(12));
      expect(StoreConfig.displayName, isNotEmpty);
    });

    test('is an iPhone app, played upright', () {
      final families = RegExp(r'TARGETED_DEVICE_FAMILY = ([^;]+);')
          .allMatches(project)
          .map((m) => m.group(1))
          .toSet();
      expect(families, {'1'}, reason: 'iPhone only: no iPad screenshots');
      final orientations = RegExp(
        r'<key>UISupportedInterfaceOrientations</key>\s*<array>(.*?)</array>',
        dotAll: true,
      ).firstMatch(plist)!.group(1)!;
      expect(
        RegExp(r'<string>(\w+)</string>')
            .allMatches(orientations)
            .map((m) => m.group(1)),
        ['UIInterfaceOrientationPortrait'],
      );
    });

    test('answers the questions Apple asks of every upload', () {
      // Tracking: the reason shown in Apple's prompt.
      final tracking = plistString('NSUserTrackingUsageDescription');
      expect(tracking, isNotNull);
      expect(tracking!.length, greaterThan(30));
      // Export compliance: no encryption of its own.
      expect(
        plist,
        matches(RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>')),
      );
      // Google's list of ad networks that may count installs.
      final networks = RegExp(r'<string>([a-z0-9]+\.skadnetwork)</string>')
          .allMatches(plist)
          .map((m) => m.group(1))
          .toList();
      expect(networks.length, greaterThanOrEqualTo(49));
      expect(
        networks.toSet(),
        hasLength(networks.length),
        reason: 'no repeats',
      );
      expect(networks, contains('cstr6suwn9.skadnetwork'), reason: 'Google');
      // A launch screen.
      expect(plistString('UILaunchStoryboardName'), 'LaunchScreen');
    });

    test('the launch screen is the studio\'s logo on black, the size the '
        'app\'s own opening screen draws it', () {
      final launch = read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
      expect(
        launch,
        contains(
          '<color key="backgroundColor" red="0" green="0" blue="0" alpha="1"',
        ),
      );
      expect(launch, contains('contentMode="center" image="LaunchImage"'));
      const folder = 'ios/Runner/Assets.xcassets/LaunchImage.imageset';
      for (final (name, scale) in [
        ('LaunchImage.png', 1),
        ('LaunchImage@2x.png', 2),
        ('LaunchImage@3x.png', 3),
      ]) {
        final (width, height) = pngSize('$folder/$name');
        expect(width, const StudioIntro(child: SizedBox()).logoWidth * scale);
        expect(width / height, closeTo(StudioLogo.aspectRatio, 0.01));
      }
    });

    test('Android\'s launch screen is the same logo on black', () {
      const res = 'android/app/src/main/res';
      for (final folder in ['drawable', 'drawable-v21']) {
        final background = read('$res/$folder/launch_background.xml');
        expect(background, contains('@android:color/black'));
        expect(background, contains('android:src="@drawable/launch_logo"'));
      }
      for (final (folder, scale) in [
        ('mdpi', 1.0),
        ('hdpi', 1.5),
        ('xhdpi', 2.0),
        ('xxhdpi', 3.0),
        ('xxxhdpi', 4.0),
      ]) {
        final (width, _) = pngSize('$res/drawable-$folder/launch_logo.png');
        expect(width, 240 * scale);
        // Android 12 and later: a 288 dp square, logo inside its circle.
        expect(pngSize('$res/drawable-$folder/launch_splash_icon.png'), (
          (288 * scale).round(),
          (288 * scale).round(),
        ));
      }
      // Every variant of the launch theme (day, night, Android 12+) uses it.
      for (final folder in [
        'values',
        'values-night',
        'values-v31',
        'values-night-v31',
      ]) {
        final styles = read('$res/$folder/styles.xml');
        expect(styles, contains('@drawable/launch_background'), reason: folder);
        if (folder.endsWith('v31')) {
          expect(
            styles,
            contains(
              '<item name="android:windowSplashScreenBackground">'
              '@android:color/black</item>',
            ),
          );
          expect(styles, contains('@drawable/launch_splash_icon'));
        }
      }
    });

    test('has every icon the project lists, and none is see-through', () {
      const folder = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      final names = RegExp(r'"filename" : "([^"]+)"')
          .allMatches(read('$folder/Contents.json'))
          .map((m) => m.group(1)!)
          .toSet();
      expect(names, contains('Icon-App-1024x1024@1x.png'));
      for (final name in names) {
        final bytes = File('$folder/$name').readAsBytesSync();
        // PNG: 8 bytes of signature, then the IHDR chunk. Byte 25 is the
        // color type: 2 is plain RGB. (4 and 6 have transparency, which
        // Apple refuses in an app icon.)
        expect(bytes.sublist(1, 4), 'PNG'.codeUnits, reason: name);
        expect(bytes[25], 2, reason: '$name must have no transparency');
        final width = bytes.buffer.asByteData().getUint32(16);
        final height = bytes.buffer.asByteData().getUint32(20);
        expect(width, height, reason: name);
        if (name.startsWith('Icon-App-1024')) expect(width, 1024);
      }
    });
  });

  group('"Remove Ads"', () {
    test('is sold under the product id App Store Connect will have', () {
      expect(
        StoreConfig.removeAdsProductId,
        'com.cngproductions.sudoku.removeads',
      );
      expect(
        StoreConfig.removeAdsProductId,
        startsWith('${StoreConfig.iosBundleId}.'),
      );
      expect(read('lib/main.dart'), contains('StoreConfig.removeAdsProductId'));
    });
  });

  group('the privacy and support pages', () {
    final pages = {
      for (final path in [
        'index.html',
        'privacy/index.html',
        'support/index.html',
      ])
        path: read('store/site/$path'),
    };

    test('are where the game and the App Store listing say they are', () {
      expect(privacyPolicyUrl, '${StoreConfig.siteUrl}/privacy/');
      expect(supportUrl, '${StoreConfig.siteUrl}/support/');
      expect(StoreConfig.siteUrl, startsWith('https://'));
      expect(StoreConfig.siteUrl, endsWith('/sudoku'));
      // The deploy puts them there.
      expect(
        read('../../.github/workflows/deploy-pages.yml'),
        contains('cp -r apps/sudoku/store/site site/sudoku'),
      );
    });

    test('name the studio, the seller and the contact address from the '
        'config, and nothing is left unfilled', () {
      for (final MapEntry(key: path, value: html) in pages.entries) {
        expect(html, isNot(contains('{{')), reason: path);
        expect(html, contains(StoreConfig.studioName), reason: path);
        expect(html, contains(StoreConfig.sellerName), reason: path);
        final mails = RegExp(r'mailto:([^"]+)"')
            .allMatches(html)
            .map((m) => m.group(1))
            .toSet();
        expect(mails, {StoreConfig.contactEmail}, reason: path);
      }
    });

    test('the policy is honest about the ads', () {
      final policy = pages['privacy/index.html']!;
      for (final must in [
        'Google AdMob',
        'advertising identifier',
        'IP address',
        'general location',
        'Ask App Not to Track',
        'Privacy choices',
        'Remove ads',
        'policies.google.com/technologies/partner-sites',
        'Last updated: ${StoreConfig.privacyPolicyDate}',
      ]) {
        expect(policy, contains(must), reason: must);
      }
    });

    test('show the studio\'s logo, small', () {
      for (final MapEntry(key: path, value: html) in pages.entries) {
        final image = RegExp(r'<img class="studio" src="([^"]+)" alt="([^"]+)"')
            .firstMatch(html);
        expect(image, isNotNull, reason: path);
        expect(image!.group(2), StoreConfig.studioName);
        final base = File('store/site/$path').parent.path;
        expect(File('$base/${image.group(1)}').existsSync(), isTrue);
      }
    });

    test('every link on them goes somewhere real', () {
      for (final MapEntry(key: path, value: html) in pages.entries) {
        final links = RegExp(r'<a href="([^"]+)"')
            .allMatches(html)
            .map((m) => m.group(1)!);
        expect(links, isNotEmpty);
        for (final link in links) {
          if (link.startsWith('mailto:')) continue;
          if (link.startsWith('https://')) continue;
          // A link to another of our pages: that page must exist.
          expect(link, isNot(startsWith('http:')), reason: '$path: $link');
          final base = File('store/site/$path').parent.path;
          final target = File('$base/${link}index.html');
          expect(
            target.existsSync(),
            isTrue,
            reason: '$path links to $link, which is not a page',
          );
        }
      }
    });

    test('for now the contact address is the placeholder', () {
      // Delete this test when the real address goes in. Until then it is
      // a reminder that ".example" reaches nobody: Apple will not accept
      // a support page without a way to reach the developer.
      expect(StoreConfig.contactEmail, endsWith('.example'));
    });
  });

  group('Settings', () {
    testWidgets('link to the privacy policy and to support, and say who '
        'made the game', (tester) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final services = sudokuServices();
      await services.settings.setTutorialSeen(true);
      await tester.pumpWidget(SudokuApp(services: services));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      final links = services.links as RecordingLinkOpener;
      await tester.scrollUntilVisible(find.text('Help and support'), 200);
      await tester.tap(find.text('Privacy policy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Help and support'));
      await tester.pumpAndSettle();
      expect(links.opened, [
        Uri.parse('https://skiles6389.github.io/Small-games-/sudoku/privacy/'),
        Uri.parse('https://skiles6389.github.io/Small-games-/sudoku/support/'),
      ]);
      await tester.scrollUntilVisible(
        find.text('Made by ${StoreConfig.studioName}'),
        200,
      );
      expect(find.text('Made by CnG Productions'), findsOneWidget);
      // "Restore purchases" is there, as Apple requires.
      expect(find.text('Restore purchases', skipOffstage: false), findsOne);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('opening the game', () {
    testWidgets('shows the studio\'s logo for a moment, then the home '
        'screen', (tester) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final services = sudokuServices();
      await services.settings.setTutorialSeen(true);
      // As lib/main.dart starts it.
      expect(
        read('lib/main.dart'),
        contains('StudioIntro(logo: logo, child: app)'),
      );
      await tester.pumpWidget(
        SudokuApp(
          services: services,
          introBuilder: (app) => StudioIntro(child: app),
        ),
      );
      final intro = find.byKey(const ValueKey('studio-intro'));
      expect(intro, findsOneWidget);
      expect(find.bySemanticsLabel(StudioLogo.name), findsOneWidget);
      expect(find.text('New game').hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(intro, findsOneWidget, reason: 'about a second and a half');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(intro, findsNothing);
      expect(find.text('New game').hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('the listing draft', () {
    final listing = read('store/listing.md');

    test('gives Apple\'s fields in sizes Apple accepts', () {
      String field(String name) {
        final match = RegExp(
          '\\*\\*$name\\*\\*.*?```\\n(.*?)\\n```',
          dotAll: true,
        ).firstMatch(listing);
        expect(match, isNotNull, reason: 'no "$name" in store/listing.md');
        return match!.group(1)!;
      }

      expect(field('Subtitle').length, lessThanOrEqualTo(30));
      expect(field('Promotional text').length, lessThanOrEqualTo(170));
      expect(field('Description').length, lessThanOrEqualTo(4000));
      final keywords = field('Keywords');
      expect(keywords.length, lessThanOrEqualTo(100));
      expect(keywords, isNot(contains(', ')), reason: 'spaces waste letters');
      for (final match in RegExp(
        r'^\d\. `([^`]+)`',
        multiLine: true,
      ).allMatches(listing.split('## Name')[1].split('##')[0])) {
        expect(
          match.group(1)!.length,
          lessThanOrEqualTo(30),
          reason: 'App Store names are 30 letters at most',
        );
      }
    });

    test('names the ids and pages that are in the config', () {
      expect(listing, contains(StoreConfig.iosBundleId));
      expect(listing, contains(StoreConfig.removeAdsProductId));
      expect(listing, contains(privacyPolicyUrl));
      expect(listing, contains(supportUrl));
    });

    test('records the chosen App Store name', () {
      expect(StoreConfig.publicName, 'Rainfall Sudoku: Calm Daily');
      expect(StoreConfig.publicName.length, lessThanOrEqualTo(30));
      expect(StoreConfig.displayName, 'Sudoku');
      expect(listing, contains('`Rainfall Sudoku: Calm Daily`'));
      expect(listing, contains('**App Store name (chosen):**'));
    });
  });
}
