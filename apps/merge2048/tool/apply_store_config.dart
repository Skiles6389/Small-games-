// Copies the values in lib/store_config.dart into the files that Xcode,
// Android and the web site read (they can not read Dart).
//
// Run from apps/merge2048 after changing lib/store_config.dart:
//
//     dart run tool/apply_store_config.dart
//
// It writes:
//
//   ios/Flutter/Store.xcconfig               the name under the icon and
//                                            the AdMob app id (Info.plist
//                                            reads both from there)
//   ios/Runner.xcodeproj/project.pbxproj     the bundle id
//   android/app/src/main/AndroidManifest.xml the AdMob app id
//   store/site/**/index.html                 the privacy, support and
//                                            landing pages, from the
//                                            templates in store/pages/
//   store/site/cng-productions-logo.svg      the studio's logo for those
//                                            pages, copied from game_core
//
// test/store_config_test.dart checks the same files, so a change that
// skips this step fails the tests.
import 'dart:io';

/// The constants of `StoreConfig`, by name.
Map<String, String> readConfig(String source) {
  final values = <String, String>{};
  // `static const name = 'value';`, where the value may be on the next
  // line and may be several string literals in a row.
  final constant = RegExp(
    "static const (\\w+)\\s*=\\s*((?:'[^']*'\\s*)+);",
    multiLine: true,
  );
  for (final match in constant.allMatches(source)) {
    values[match.group(1)!] = RegExp("'([^']*)'")
        .allMatches(match.group(2)!)
        .map((m) => m.group(1)!)
        .join();
  }
  return values;
}

String _html(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Fills a page template in: `{{name}}` becomes the config value of that
/// name (made safe for HTML), and `{{style}}`, `{{header}}` and
/// `{{footer}}` become the shared pieces. `{{root}}` becomes [root]: the
/// way from the page to the top of the site ("" or "../").
String renderPage(
  String template,
  Map<String, String> config, {
  required String style,
  required String header,
  required String footer,
  String root = '',
}) {
  String fill(String text) => text.replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (
    match,
  ) {
    final name = match.group(1)!;
    if (name == 'root') return root;
    final value = config[name];
    if (value == null) {
      throw StateError('{{$name}} is not a constant in lib/store_config.dart');
    }
    return _html(value);
  });

  return fill(
    template
        .replaceAll('{{style}}', style.trimRight())
        .replaceAll('{{header}}', header.trimRight())
        .replaceAll('{{footer}}', footer.trimRight()),
  );
}

/// What ios/Flutter/Store.xcconfig should say.
String renderXcconfig(Map<String, String> config) =>
    '''
// Written by tool/apply_store_config.dart from lib/store_config.dart.
// Do not edit by hand: change lib/store_config.dart and run the tool.
//
// Info.plist reads these: the name under the icon, and the AdMob app id.
APP_DISPLAY_NAME = ${config['displayName']}
ADMOB_APP_ID = ${config['admobAppIdIos']}
''';

/// Every generated page, by its path under store/site/.
Map<String, String> renderSite(
  Map<String, String> config,
  String Function(String name) template,
) {
  String page(String name, {required String root}) => renderPage(
    template(name),
    config,
    style: template('_style.css'),
    header: template('_header.html'),
    footer: template('_footer.html'),
    root: root,
  );
  return {
    'index.html': page('index.html', root: ''),
    'privacy/index.html': page('privacy.html', root: '../'),
    'support/index.html': page('support.html', root: '../'),
  };
}

/// The project file with [bundleId] as the app's id (and the test
/// bundle's, which is the same with `.RunnerTests` on the end).
String withBundleId(String project, String bundleId) =>
    project.replaceAllMapped(
      RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]*?(\.RunnerTests)?;'),
      (match) =>
          'PRODUCT_BUNDLE_IDENTIFIER = $bundleId${match.group(1) ?? ''};',
    );

/// The Android manifest with [appId] as the AdMob app id.
String withAndroidAdMobId(String manifest, String appId) {
  final entry = RegExp(
    r'(android:name="com\.google\.android\.gms\.ads\.APPLICATION_ID"\s+'
    r'android:value=")[^"]*(")',
  );
  if (!entry.hasMatch(manifest)) {
    throw StateError('AndroidManifest.xml has no AdMob app id entry');
  }
  return manifest.replaceFirstMapped(
    entry,
    (match) => '${match.group(1)}$appId${match.group(2)}',
  );
}

void _write(String path, String content) {
  final file = File(path);
  final before = file.existsSync() ? file.readAsStringSync() : null;
  if (before == content) {
    stdout.writeln('unchanged  $path');
    return;
  }
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
  stdout.writeln('updated    $path');
}

void main() {
  if (!File('lib/store_config.dart').existsSync()) {
    stderr.writeln('Run this from apps/merge2048.');
    exit(1);
  }
  final config = readConfig(File('lib/store_config.dart').readAsStringSync());

  _write('ios/Flutter/Store.xcconfig', renderXcconfig(config));

  const project = 'ios/Runner.xcodeproj/project.pbxproj';
  _write(
    project,
    withBundleId(File(project).readAsStringSync(), config['iosBundleId']!),
  );

  const manifest = 'android/app/src/main/AndroidManifest.xml';
  _write(
    manifest,
    withAndroidAdMobId(
      File(manifest).readAsStringSync(),
      config['admobAppIdAndroid']!,
    ),
  );

  final site = renderSite(
    config,
    (name) => File('store/pages/$name').readAsStringSync(),
  );
  for (final MapEntry(key: path, value: html) in site.entries) {
    _write('store/site/$path', html);
  }
  // The studio's logo, small, at the foot of every page.
  _write(siteLogo, File(studioLogo).readAsStringSync());
}

/// The studio's logo (white, on nothing), shared by every game.
const studioLogo =
    '../../packages/game_core/assets/branding/cng_productions_logo_white.svg';

/// Its copy among the pages.
const siteLogo = 'store/site/cng-productions-logo.svg';
