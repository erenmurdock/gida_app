import '../../../../core/crash/crash_reporting.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/order.dart';
import '../order_error_message.dart';
import '../providers/order_actions.dart';
import 'order_rating_prompt.dart';
import 'order_status_tag.dart';

/// Siparişlerim > Geçmiş satırı; teslim alınıp puanlanmamışsa yıldızlar.
class PastOrderTile extends ConsumerStatefulWidget {
  const PastOrderTile({super.key, required this.order, required this.now});

  final Order order;
  final DateTime now;

  /// "Dün · 1 paket · 80 ₺"; iptalde "… · 70 ₺ iade edildi".
  static String detailsFor(Order order, DateTime now) {
    final price = Formatters.price(order.totalPrice);
    final amount = order.status.isCancelled ? '$price iade edildi' : price;
    return '${Formatters.orderDate(order.pickupStart, now)} · '
        '${order.quantity} paket · $amount';
  }

  @override
  ConsumerState<PastOrderTile> createState() => _PastOrderTileState();
}

class _PastOrderTileState extends ConsumerState<PastOrderTile> {
  /// Kaydedilirken yıldızlar hemen kaybolsun diye verilen puan.
  int? _submittedRating;

  Future<void> _rate(int rating) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _submittedRating = rating);
    try {
      await ref.read(orderActionsProvider).rate(widget.order, rating);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Teşekkürler!')));
    } on Exception catch (error, stack) {
      reportUnexpected(error, stack, 'rate_order');
      if (mounted) setState(() => _submittedRating = null);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(orderErrorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final rating = order.rating ?? _submittedRating;
    final canRate = order.canBeRated && _submittedRating == null;
    final textTheme = Theme.of(context).textTheme;
    final detailsStyle = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.businessName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          text: PastOrderTile.detailsFor(order, widget.now),
                          children: [
                            if (rating != null) ...[
                              const TextSpan(text: ' · '),
                              const WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: AppColors.star,
                                ),
                              ),
                              TextSpan(
                                text: ' $rating',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ],
                        ),
                        style: detailsStyle,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OrderStatusTag(status: order.status),
              ],
            ),
            if (canRate) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.divider.withValues(alpha: 0.25),
                ),
              ),
              OrderRatingPrompt(onRate: _rate),
            ],
          ],
        ),
      ),
    );
  }
}
