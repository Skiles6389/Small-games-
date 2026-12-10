// Copies the game's name from lib/branding.dart into the files that phones
// and browsers read before the game starts.
//
// Run from apps/blocks after changing lib/branding.dart:
//
//     dart run tool/apply_branding.dart
//
// test/branding_test.dart checks the same four files, so a rename that
// skips this step fails the tests.
import 'dart:io';

String _constant(String source, String name) {
  final match = RegExp("const $name\\s*=\\s*((?:'[^']*'\\s*)+);")
      .firstMatch(source);
  if (match == null) {
    stderr.writeln('Could not find `const $name` in lib/branding.dart');
    exit(1);
  }
  return RegExp("'([^']*)'")
      .allMatches(match.group(1)!)
      .map((m) => m.group(1)!)
      .join();
}

void _rewrite(String path, Map<Pattern, String Function(Match)> edits) {
  final file = File(path);
  var text = file.readAsStringSync();
  for (final entry in edits.entries) {
    if (!entry.key.allMatches(text).iterator.moveNext()) {
      stderr.writeln('$path: nothing matches ${entry.key}');
      exit(1);
    }
    text = text.replaceAllMapped(entry.key, entry.value);
  }
  file.writeAsStringSync(text);
  stdout.writeln('updated $path');
}

String _xml(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('"', '&quot;');

String _json(String text) =>
    text.replaceAll(r'\', r'\\').replaceAll('"', r'\"');

void main() {
  final source = File('lib/branding.dart').readAsStringSync();
  final title = _constant(source, 'gameTitle');
  final subtitle = _constant(source, 'gameSubtitle');
  final description = _constant(source, 'gameDescription');
  final full = subtitle.isEmpty ? title : '$title: $subtitle';

  _rewrite('android/app/src/main/AndroidManifest.xml', {
    RegExp('android:label="[^"]*"'): (_) => 'android:label="${_xml(title)}"',
  });
  _rewrite('ios/Runner/Info.plist', {
    RegExp(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)'): (
      m,
    ) => '${m[1]}${_xml(title)}${m[2]}',
    RegExp(r'(<key>CFBundleName</key>\s*<string>)[^<]*(</string>)'): (m) =>
        '${m[1]}${_xml(title)}${m[2]}',
  });
  _rewrite('web/index.html', {
    RegExp('<title>[^<]*</title>'): (_) => '<title>${_xml(full)}</title>',
    RegExp('(<meta name="apple-mobile-web-app-title" content=")[^"]*(">)'): (
      m,
    ) => '${m[1]}${_xml(title)}${m[2]}',
    RegExp('(<meta name="description" content=")[^"]*(">)'): (m) =>
        '${m[1]}${_xml(description)}${m[2]}',
    RegExp('aria-label="Loading [^"]*"'): (_) =>
        'aria-label="Loading ${_xml(title)}"',
    RegExp('<div>Loading [^<]*…</div>'): (_) =>
        '<div>Loading ${_xml(title)}…</div>',
  });
  _rewrite('web/manifest.json', {
    RegExp('"name": "[^"]*"'): (_) => '"name": "${_json(full)}"',
    RegExp('"short_name": "[^"]*"'): (_) => '"short_name": "${_json(title)}"',
    RegExp('"description": "[^"]*"'): (_) =>
        '"description": "${_json(description)}"',
  });
}
