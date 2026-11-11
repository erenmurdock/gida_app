import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/clock.dart';
import '../../bag/domain/bag.dart';
import '../domain/order.dart';
import 'order_error_message.dart';
import 'providers/order_actions.dart';
import 'providers/order_providers.dart';
import 'widgets/checkout_bag_summary.dart';
import 'widgets/checkout_cancellation_note.dart';
import 'widgets/checkout_error.dart';
import 'widgets/checkout_header.dart';
import 'widgets/checkout_quantity_row.dart';
import 'widgets/pay_button.dart';
import 'widgets/payment_method_tile.dart';
import 'widgets/price_breakdown.dart';
import 'widgets/sheet_handle.dart';

/// Ödeme özetini (tasarım: design/odeme_ozeti.png) alt panel olarak açar.
/// Sipariş oluşursa onu, panel kapatılırsa `null` döndürür.
Future<Order?> showCheckoutSheet(BuildContext context, {required Bag bag}) {
  return showModalBottomSheet<Order>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    barrierColor: AppColors.textPrimary.withValues(alpha: 0.55),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (context) => CheckoutSheet(bag: bag),
  );
}

class CheckoutSheet extends ConsumerStatefulWidget {
  const CheckoutSheet({super.key, required this.bag});

  final Bag bag;

  @override
  ConsumerState<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends ConsumerState<CheckoutSheet> {
  int _quantity = 1;
  bool _submitting = false;
  String? _error;

  Bag get _bag => widget.bag;

  /// Kişi başı sınır ile kalan adetten küçük olanı (en az 1).
  int get _maxQuantity =>
      max(1, min(Order.maxPerBusinessPerDay, _bag.remainingCount));

  void _showComingSoon() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Yakında')));
  }

  Future<void> _pay() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final order = await ref
          .read(orderActionsProvider)
          .checkout(bag: _bag, quantity: _quantity);
      if (mounted) Navigator.of(context).pop(order);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = orderErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(minuteClockProvider);
    final method = ref.watch(paymentServiceProvider).savedMethod;

    return PopScope(
      canPop: !_submitting,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              CheckoutHeader(
                onClose: _submitting ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 16),
              CheckoutBagSummary(bag: _bag, now: now),
              const SizedBox(height: 16),
              CheckoutQuantityRow(
                quantity: _quantity,
                max: _maxQuantity,
                onChanged: _submitting
                    ? null
                    : (value) => setState(() {
                        _quantity = value;
                        _error = null;
                      }),
              ),
              const SizedBox(height: 16),
              PaymentMethodTile(
                method: method,
                onChange: _submitting ? null : _showComingSoon,
              ),
              const SizedBox(height: 20),
              PriceBreakdown(
                quantity: _quantity,
                unitPrice: _bag.price,
                unitOriginalPrice: _bag.originalPrice,
              ),
              const SizedBox(height: 16),
              CheckoutCancellationNote(bag: _bag, now: now),
              if (_error case final error?) ...[
                const SizedBox(height: 16),
                CheckoutError(message: error),
              ],
              const SizedBox(height: 20),
              PayButton(
                amount: _bag.price * _quantity,
                loading: _submitting,
                onPressed: _pay,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
