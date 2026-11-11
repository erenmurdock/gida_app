import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'mobile_scanner_qr_camera.dart';

enum QrCameraStatus {
  /// Kamera açılıyor (izin penceresi dahil).
  starting,

  /// Görüntü geliyor, okuma yapılabilir.
  running,

  /// Okuma durduruldu (bir kod işlenirken veya teslimden sonra).
  stopped,

  /// Kullanıcı kamera iznini vermedi.
  permissionDenied,

  /// Cihazda kamera yok veya açılamadı.
  unavailable,
}

@immutable
class QrCameraState {
  const QrCameraState({
    this.status = QrCameraStatus.starting,
    this.torchAvailable = false,
    this.torchOn = false,
  });

  final QrCameraStatus status;
  final bool torchAvailable;
  final bool torchOn;

  @override
  bool operator ==(Object other) =>
      other is QrCameraState &&
      other.status == status &&
      other.torchAvailable == torchAvailable &&
      other.torchOn == torchOn;

  @override
  int get hashCode => Object.hash(status, torchAvailable, torchOn);
}

/// QR okuyan kamera. Ekran yalnızca bu arayüzü bilir; uygulamada
/// `mobile_scanner`, testlerde sahte kamera kullanılır.
abstract class QrCamera {
  /// Okunan QR içerikleri (aynı kod art arda birden çok gelebilir).
  Stream<String> get codes;

  ValueNotifier<QrCameraState> get state;

  /// Kamera önizlemesi; ekranın tamamını kaplar.
  Widget buildPreview(BuildContext context);

  /// Okumayı başlatır; izin gerekiyorsa ister.
  Future<void> start();

  /// Okumayı durdurur (aynı kod tekrar okunmasın).
  Future<void> stop();

  Future<void> toggleTorch();

  void dispose();
}

/// Her tarama ekranı kendi kamerasını oluşturur ve kapatırken `dispose`
/// eder. Testlerde sahte kamerayla ezilir.
final qrCameraFactoryProvider = Provider<QrCamera Function()>(
  (ref) => MobileScannerQrCamera.new,
);
