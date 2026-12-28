import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the dialler, WhatsApp and maps. DIAL only: the app never places a
/// call and needs no call permission. Every method answers false instead of
/// throwing, and nothing here logs: an error message could quote the number.
abstract interface class ContactLauncher {
  Future<bool> dial(String phoneE164);
  Future<bool> whatsApp(String url);
  Future<bool> directions(double lat, double lng);
}

class UrlContactLauncher implements ContactLauncher {
  const UrlContactLauncher();

  Future<bool> _open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> dial(String phoneE164) => _open(Uri(scheme: 'tel', path: phoneE164));

  @override
  Future<bool> whatsApp(String url) {
    final uri = Uri.tryParse(url);
    // Only the WhatsApp link the server builds is opened.
    if (uri == null || uri.scheme != 'https' || uri.host != 'wa.me') return Future.value(false);
    return _open(uri);
  }

  @override
  Future<bool> directions(double lat, double lng) {
    final uri = defaultTargetPlatform == TargetPlatform.android
        ? Uri.parse('geo:$lat,$lng?q=$lat,$lng')
        : Uri.https('maps.apple.com', '/', {'daddr': '$lat,$lng'});
    return _open(uri);
  }
}
