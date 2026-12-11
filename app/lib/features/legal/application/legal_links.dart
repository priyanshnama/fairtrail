import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Public policy pages, hosted on the landing site.
class LegalLinks {
  const LegalLinks._();

  static final privacy = Uri.parse('https://fairtrail.ganax.app/privacy');
  static final terms = Uri.parse('https://fairtrail.ganax.app/terms');
}

/// Opens a URL outside the app. Returns false when nothing could handle it.
typedef UrlOpener = Future<bool> Function(Uri url);

/// Overridable so tests record the URL instead of launching a browser.
final urlOpenerProvider = Provider<UrlOpener>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);
