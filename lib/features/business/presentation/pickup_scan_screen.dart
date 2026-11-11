import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../orders/domain/order.dart';
import '../../orders/domain/pickup_exception.dart';
import '../../orders/domain/pickup_qr.dart';
import 'pickup_error_message.dart';
import 'providers/pickup_actions.dart';
import 'scanner/qr_camera.dart';
import 'widgets/scan/camera_unavailable_message.dart';
import 'widgets/scan/manual_code_panel.dart';
import 'widgets/scan/pickup_success_view.dart';
import 'widgets/scan/scan_alert.dart';
import 'widgets/scan/scan_top_bar.dart';
import 'widgets/scan/scanner_frame.dart';

/// Teslim et · QR okut (tasarım: design/qr_okut.png; `/business/scan`).
///
/// QR okununca veya kod gönderilince kamera durur; aynı kod iki kez
/// işlenmez. Hata olursa kırmızı kutu gösterilir ve tarama sürer (aynı
/// hatalı QR kutu kapanana kadar yok sayılır). Teslim saati başlamadıysa
/// onay istenir. Başarıda titreşim ve teslim özeti.
class PickupScanScreen extends ConsumerStatefulWidget {
  const PickupScanScreen({super.key});

  @override
  ConsumerState<PickupScanScreen> createState() => _PickupScanScreenState();
}

sealed class _Alert {
  const _Alert();
}

class _ErrorAlert extends _Alert {
  const _ErrorAlert(this.message);

  final String message;
}

class _EarlyAlert extends _Alert {
  const _EarlyAlert(this.input);

  final PickupInput input;
}

class _PickupScanScreenState extends ConsumerState<PickupScanScreen>
    with WidgetsBindingObserver {
  late final QrCamera _camera = ref.read(qrCameraFactoryProvider)();
  late final StreamSubscription<String> _codes;
  final _codeController = TextEditingController();

  bool _verifying = false;
  _Alert? _alert;
  Order? _delivered;

  /// Son hatalı QR; hata kutusu açıkken tekrar okunursa yok sayılır.
  String? _lastFailedPayload;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _codes = _camera.codes.listen(_onQr);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_codes.cancel());
    _camera.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Ayarlardan izin verip dönünce kamerayı yeniden dene.
    if (state == AppLifecycleState.resumed &&
        _camera.state.value.status == QrCameraStatus.permissionDenied) {
      unawaited(_camera.start());
    }
  }

  bool get _idle => !_verifying && _delivered == null && _alert is! _EarlyAlert;

  void _onQr(String payload) {
    if (!_idle) return;
    if (_alert != null && payload == _lastFailedPayload) return;
    unawaited(_verify(QrPickupInput(payload)));
  }

  Future<void> _verify(PickupInput input, {bool allowEarly = false}) async {
    if (_verifying || _delivered != null) return;
    setState(() {
      _verifying = true;
      if (!allowEarly) _alert = null;
    });
    unawaited(_camera.stop());

    try {
      final order = await ref
          .read(pickupActionsProvider)
          .verify(input, allowEarly: allowEarly);
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      FocusScope.of(context).unfocus();
      _codeController.clear();
      setState(() {
        _delivered = order;
        _alert = null;
        _lastFailedPayload = null;
      });
    } on PickupTooEarlyException {
      if (!mounted) return;
      setState(() => _alert = _EarlyAlert(input));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _alert = _ErrorAlert(pickupErrorMessage(error));
        _lastFailedPayload = input is QrPickupInput ? input.payload : null;
      });
      unawaited(HapticFeedback.vibrate());
      unawaited(_camera.start()); // taramaya devam
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _closeAlert() {
    setState(() {
      _alert = null;
      _lastFailedPayload = null;
    });
    unawaited(_camera.start());
  }

  void _nextCustomer() {
    setState(() {
      _delivered = null;
      _alert = null;
      _lastFailedPayload = null;
    });
    unawaited(_camera.start());
  }

  void _backToPanel() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.business);
    }
  }

  Widget? _buildAlert() => switch (_alert) {
    null => null,
    _ErrorAlert(:final message) => ScanErrorBox(
      message: message,
      onClose: _closeAlert,
    ),
    _EarlyAlert(:final input) => EarlyPickupWarning(
      message: earlyPickupMessage,
      busy: _verifying,
      onConfirm: () => _verify(input, allowEarly: true),
      onCancel: _closeAlert,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final delivered = _delivered;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: delivered == null
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.textPrimary,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Kamera önizlemesi teslim özeti açıkken de ağaçta kalır.
            Offstage(
              offstage: delivered != null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildCameraArea(context)),
                  ManualCodePanel(
                    controller: _codeController,
                    verifying: _verifying && _alert is! _EarlyAlert,
                    onVerify: (code) => _verify(CodePickupInput(code)),
                    alert: _buildAlert(),
                  ),
                ],
              ),
            ),
            if (delivered != null)
              Positioned.fill(
                child: PickupSuccessView(
                  order: delivered,
                  onNext: _nextCustomer,
                  onBackToPanel: _backToPanel,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraArea(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: _camera.state,
      builder: (context, state, _) {
        final blocked =
            state.status == QrCameraStatus.permissionDenied ||
            state.status == QrCameraStatus.unavailable;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (!blocked) _camera.buildPreview(context),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  ScanTopBar(
                    onBack: _backToPanel,
                    torchOn: state.torchOn,
                    onToggleTorch: state.torchAvailable
                        ? _camera.toggleTorch
                        : null,
                  ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: blocked
                            ? SizedBox(
                                width: 360,
                                child: CameraUnavailableMessage(
                                  permissionDenied:
                                      state.status ==
                                      QrCameraStatus.permissionDenied,
                                  onOpenSettings: openAppSettings,
                                ),
                              )
                            : const _ScanGuide(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScanGuide extends StatelessWidget {
  const _ScanGuide();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ScannerFrame(),
          const SizedBox(height: 20),
          Text(
            'Müşterinin QR kodunu çerçeveye hizala',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.onPrimary.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}
