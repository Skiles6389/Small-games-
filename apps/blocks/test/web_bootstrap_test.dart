import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The HTML splash in `web/index.html` stays on screen forever unless
/// `web/flutter_bootstrap.js` removes it after Flutter boots. Sudoku and
/// Minefield ship that file; Block Drop must too or the playtest looks
/// stuck on "Loading…" (especially on iPhone Safari).
void main() {
  test('web/flutter_bootstrap.js fades out the #splash after runApp', () {
    final file = File('web/flutter_bootstrap.js');
    expect(file.existsSync(), isTrue, reason: 'missing web/flutter_bootstrap.js');
    final text = file.readAsStringSync();
    expect(text, contains("getElementById('splash')"));
    expect(text, contains('classList.add('));
    expect(text, contains('hidden'));
    expect(text, contains('onEntrypointLoaded'));
    expect(text, contains('runApp'));
  });
}
