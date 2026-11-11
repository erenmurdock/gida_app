import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'qr_camera.dart';

/// `mobile_scanner` ile gerçek kamera. İzni `mobile_scanner` ister
/// (iOS metni Info.plist `NSCameraUsageDescription`, Android `CAMERA`).
class MobileScannerQrCamera implements QrCamera {
  MobileScannerQrCamera() {
    _controller.addListener(_sync);
    _subscription = _controller.barcodes.listen(_onBarcodes);
  }

  // Tekrarları ekran ayıklar; `noDuplicates` hatadan sonra aynı QR'ın
  // yeniden okunmasını engellerdi.
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  final _codes = StreamController<String>.broadcast();
  late final StreamSubscription<BarcodeCapture> _subscription;

  @override
  final state = ValueNotifier(const QrCameraState());

  @override
  Stream<String> get codes => _codes.stream;

  void _sync() {
    final value = _controller.value;
    final error = value.error;
    final QrCameraStatus status;
    if (error != null) {
      status = error.errorCode == MobileScannerErrorCode.permissionDenied
          ? QrCameraStatus.permissionDenied
          : QrCameraStatus.unavailable;
    } else if (value.isRunning) {
      status = QrCameraStatus.running;
    } else if (value.isStarting || !value.isInitialized) {
      status = QrCameraStatus.starting;
    } else {
      status = QrCameraStatus.stopped;
    }
    state.value = QrCameraState(
      status: status,
      torchAvailable:
          value.isRunning && value.torchState != TorchState.unavailable,
      torchOn: value.torchState == TorchState.on,
    );
  }

  void _onBarcodes(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.isNotEmpty) _codes.add(raw);
    }
  }

  @override
  Widget buildPreview(BuildContext context) => MobileScanner(
    controller: _controller,
    // Hata ve bekleme durumlarını ekran kendisi gösterir.
    errorBuilder: (context, error) => const SizedBox.shrink(),
    placeholderBuilder: (context) => const SizedBox.shrink(),
  );

  @override
  Future<void> start() async {
    try {
      await _controller.start();
    } on MobileScannerException {
      _sync(); // hata `value.error` üzerinden gösterilir
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _controller.stop();
    } on MobileScannerException {
      _sync();
    }
  }

  @override
  Future<void> toggleTorch() async {
    try {
      await _controller.toggleTorch();
    } on MobileScannerException {
      _sync();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_sync);
    unawaited(_subscription.cancel());
    unawaited(_codes.close());
    unawaited(_controller.dispose());
    state.dispose();
  }
}
