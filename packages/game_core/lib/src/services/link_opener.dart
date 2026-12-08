import 'package:url_launcher/url_launcher.dart';

/// Opens a web page outside the game (the privacy policy, the support
/// page).
abstract class LinkOpener {
  const LinkOpener();

  /// True if the page was handed to a browser.
  Future<bool> open(Uri link);
}

/// Hands the page to the phone's browser.
class BrowserLinkOpener extends LinkOpener {
  const BrowserLinkOpener();

  @override
  Future<bool> open(Uri link) async {
    try {
      return await launchUrl(link, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}

/// Opens nothing and remembers what it was asked for. Meant for tests.
class RecordingLinkOpener extends LinkOpener {
  RecordingLinkOpener({this.succeeds = true});

  final List<Uri> opened = [];

  /// What [open] answers.
  bool succeeds;

  @override
  Future<bool> open(Uri link) async {
    opened.add(link);
    return succeeds;
  }
}
