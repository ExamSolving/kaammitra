import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:url_launcher/url_launcher.dart';

class DeviceLinkOpener implements LinkOpener {
  const DeviceLinkOpener();

  static const Map<String, String> _app = <String, String>{
    'id': 'com.appvora.kaammitra',
  };

  @override
  Future<bool> call(String phone) => _open(Uri(scheme: 'tel', path: phone));

  @override
  Future<bool> whatsapp(String phone, {required String text}) =>
      _open(whatsappLink(phone, text));

  /// Google Maps, or its web page when the app is missing.
  @override
  Future<bool> directions(GeoPosition place) => _open(
    Uri.https('www.google.com', '/maps/dir/', <String, String>{
      'api': '1',
      'destination': '${place.latitude},${place.longitude}',
    }),
  );

  /// The Play Store app, or its web page on phones without it.
  @override
  Future<bool> store() async =>
      await _open(
        Uri(scheme: 'market', host: 'details', queryParameters: _app),
      ) ||
      await _open(Uri.https('play.google.com', '/store/apps/details', _app));

  /// The official link. Without WhatsApp it opens a page in the browser.
  static Uri whatsappLink(String phone, String text) => Uri(
    scheme: 'https',
    host: 'wa.me',
    path: phone.replaceAll('+', ''),
    // Spaces as %20; WhatsApp would show a plus sign.
    query: 'text=${Uri.encodeComponent(text)}',
  );

  static Future<bool> _open(Uri link) async {
    try {
      return await launchUrl(link, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  }
}
