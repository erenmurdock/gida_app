import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/support_constants.dart';

/// Destek e-postası gövdesi: üstte kullanıcının yazacağı boş alan, altta
/// YALNIZCA teknik bilgi. KVKK: telefon, ad, konum, sipariş, kullanıcı
/// kimliği, cihaz modeli ASLA.
String supportMailBody({
  required String appVersion,
  required String platform,
}) =>
    '\n\n\n'
    '--------------------\n'
    'Teknik bilgi (lütfen silme)\n'
    'Uygulama sürümü: $appVersion\n'
    'Platform: $platform\n';

/// `mailto:` adresi. Boşluklar `%20` ile kodlanır (`Uri(queryParameters)`
/// `+` üretir ve bazı e-posta uygulamaları bunu olduğu gibi gösterir).
Uri buildSupportMailto({required String appVersion, required String platform}) {
  final subject = Uri.encodeComponent(SupportConstants.mailSubject);
  final body = Uri.encodeComponent(
    supportMailBody(appVersion: appVersion, platform: platform),
  );
  return Uri.parse(
    'mailto:${SupportConstants.email}?subject=$subject&body=$body',
  );
}

/// Uygulama sürümü ("1.0.0 (3)"); okunamazsa "bilinmiyor". Testte ezilir.
final appVersionProvider = Provider<Future<String> Function()>((ref) {
  return () async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.buildNumber.isEmpty
          ? info.version
          : '${info.version} (${info.buildNumber})';
    } on Object {
      return 'bilinmiyor';
    }
  };
});

/// "Android 14" / "iOS 17.4". Model ya da kimlik YOK; okunamazsa yalnızca
/// "Android" / "iOS". Testte ezilir.
final platformLabelProvider = Provider<Future<String> Function()>((ref) {
  return () async {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        try {
          final info = await DeviceInfoPlugin().androidInfo;
          return 'Android ${info.version.release}';
        } on Object {
          return 'Android';
        }
      case TargetPlatform.iOS:
        try {
          final info = await DeviceInfoPlugin().iosInfo;
          return 'iOS ${info.systemVersion}';
        } on Object {
          return 'iOS';
        }
      default:
        return defaultTargetPlatform.name;
    }
  };
});

/// `mailto:` açıcı; testte ezilir. Açılamazsa `false`.
final mailLauncherProvider = Provider<Future<bool> Function(Uri)>((ref) {
  return (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
});

/// Destek eylemleri.
class SupportContact {
  const SupportContact(this._ref);

  final Ref _ref;

  Future<void> copyAddress() =>
      Clipboard.setData(const ClipboardData(text: SupportConstants.email));

  /// E-posta uygulamasını açar. Açılamazsa (uygulama yok, istisna) adresi
  /// panoya kopyalar ve `false` döner.
  Future<bool> sendEmail() async {
    final version = await _ref.read(appVersionProvider)();
    final platform = await _ref.read(platformLabelProvider)();
    final uri = buildSupportMailto(appVersion: version, platform: platform);
    try {
      if (await _ref.read(mailLauncherProvider)(uri)) return true;
    } on Object {
      // Aşağıda geri dönüş.
    }
    await copyAddress();
    return false;
  }
}

final supportContactProvider = Provider<SupportContact>(SupportContact.new);
