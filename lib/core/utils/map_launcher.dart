import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Telefonun harita uygulamasında bir konumu açar.
abstract final class MapLauncher {
  /// Başarılıysa `true`. Önce platformun harita uygulaması, olmazsa
  /// tarayıcıda Google Haritalar denenir.
  static Future<bool> openLocation({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    final coords = '$latitude,$longitude';
    final native = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => Uri.https(
        'maps.apple.com',
        '/',
        {'q': label, 'll': coords},
      ),
      TargetPlatform.android => Uri.parse(
        'geo:$coords?q=$coords(${Uri.encodeComponent(label)})',
      ),
      _ => null,
    };
    final web = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': coords,
    });

    for (final uri in [?native, web]) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return true;
        }
      } on Exception {
        // Sıradaki adresi dene.
      }
    }
    return false;
  }
}
