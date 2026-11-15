import '../../../core/crash/crash_reporting.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/map_launcher.dart';
import '../../../core/widgets/error_retry.dart';
import '../../bag/presentation/widgets/circle_icon_button.dart';
import '../../bag/presentation/widgets/pickup_info_card.dart';
import '../../notifications/presentation/notification_permission_prompt.dart';
import '../domain/order.dart';
import 'order_error_message.dart';
import 'providers/order_actions.dart';
import 'providers/order_providers.dart';
import 'widgets/cancel_order_dialog.dart';
import 'widgets/confirmation_header.dart';
import 'widgets/order_cancel_section.dart';
import 'widgets/pickup_code_card.dart';

/// Sipariş onayı ve teslim kodu (tasarım: design/siparis_onay.png).
/// Alt navigasyon barının üzerinde tam ekran açılır.
class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderByIdProvider(orderId));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: CircleIconButton(
                    icon: Icons.close,
                    tooltip: 'Kapat',
                    // Siparişlerim'den açıldıysa oraya, değilse Keşfet'e.
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go(AppRoutes.discover),
                  ),
                ),
              ),
              Expanded(
                child: order.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: ErrorRetry(
                      message: 'Sipariş yüklenemedi.',
                      onRetry: () => ref.invalidate(orderByIdProvider(orderId)),
                    ),
                  ),
                  data: (order) => order == null
                      ? const _OrderNotFound()
                      : _OrderConfirmationView(order: order),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderNotFound extends StatelessWidget {
  const _OrderNotFound();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'Sipariş bulunamadı.',
        style: Theme.of(context).textTheme.bodyLarge
            ?.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

class _OrderConfirmationView extends ConsumerStatefulWidget {
  const _OrderConfirmationView({required this.order});

  final Order order;

  @override
  ConsumerState<_OrderConfirmationView> createState() =>
      _OrderConfirmationViewState();
}

class _OrderConfirmationViewState
    extends ConsumerState<_OrderConfirmationView> {
  bool _cancelling = false;

  Order get _order => widget.order;

  @override
  void initState() {
    super.initState();
    // İlk siparişten sonra bildirim izni (cihazda bir kez sorulur).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.maybeAskNotificationPermission(context);
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openDirections() async {
    final opened = await MapLauncher.openLocation(
      latitude: _order.latitude,
      longitude: _order.longitude,
      label: _order.businessName,
    );
    if (!opened && mounted) _showMessage('Harita uygulaması açılamadı.');
  }

  Future<void> _cancel() async {
    final confirmed = await showCancelOrderDialog(context, order: _order);
    if (!confirmed || !mounted) return;

    setState(() => _cancelling = true);
    try {
      await ref.read(orderActionsProvider).cancel(_order);
      if (!mounted) return;
      _showMessage('Siparişin iptal edildi. Ücret kartına iade edilecek.');
      context.go(AppRoutes.discover);
    } on Exception catch (error, stack) {
      reportUnexpected(error, stack, 'cancel_order');
      if (!mounted) return;
      setState(() => _cancelling = false);
      _showMessage(orderErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(minuteClockProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConfirmationHeader(order: _order),
                if (_order.isActive) ...[
                  const SizedBox(height: 20),
                  PickupCodeCard(order: _order),
                ],
                const SizedBox(height: 16),
                PickupInfoCard(
                  pickupLabel: 'Teslim alma · ${_order.quantity} paket',
                  pickupWindow: Formatters.pickupWindow(
                    _order.pickupStart,
                    _order.pickupEnd,
                    now: now,
                  ),
                  addressLabel: 'Adres',
                  address: _order.address,
                  onDirections: _openDirections,
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: () => context.go(AppRoutes.orders),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  child: const Text('Siparişlerime git'),
                ),
              ),
              if (_order.isActive) ...[
                const SizedBox(height: 8),
                OrderCancelSection(
                  order: _order,
                  now: now,
                  cancelling: _cancelling,
                  onCancel: _cancel,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
