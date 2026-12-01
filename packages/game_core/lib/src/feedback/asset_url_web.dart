import 'dart:ui_web' as ui_web;

/// The URL the browser must fetch for the bundled asset [assetKey].
///
/// Web builds made with `--web-content-hash` (the GitHub Pages deploy)
/// rename every asset to include a hash, e.g. `place.21812f3f.wav`. Only
/// Flutter's own asset manager knows the new names, so anything that
/// fetches an asset by URL has to ask it.
String bundledAssetUrl(String assetKey) =>
    ui_web.assetManager.getAssetUrl(assetKey);
