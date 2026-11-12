import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/error_retry.dart';
import '../../../core/widgets/skeleton_box.dart';
import '../../bag/domain/bag.dart';
import '../domain/bag_write_exception.dart';
import 'providers/app_mode_providers.dart';
import 'providers/business_panel_providers.dart';
import 'widgets/panel/add_quantity_dialog.dart';
import 'widgets/panel/business_panel_header.dart';
import 'widgets/panel/earnings_card.dart';
import 'widgets/panel/no_bag_card.dart';
import 'widgets/panel/pending_pickups_section.dart';
import 'widgets/panel/today_bag_card.dart';

/// İşletme paneli (tasarım: design/isletme_panel.png). Müşteri alt barı yok.
class BusinessPanelScreen extends ConsumerWidget {
  const BusinessPanelScreen({super.key});

  static void _showMessage(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _refresh(WidgetRef ref) async {
    ref
      ..invalidate(todayBagProvider)
      ..invalidate(todayBusinessOrdersProvider)
      ..invalidate(monthlyEarningsProvider)
      ..invalidate(activeMembershipProvider)
      ..invalidate(activeBusinessProvider);
    await ref.read(todayBagProvider.future);
  }

  Future<void> _addQuantity(
    BuildContext context,
    WidgetRef ref,
    Bag bag,
  ) async {
    final count = await showAddQuantityDialog(context);
    if (count == null) return;
    try {
      await ref.read(businessBagActionsProvider).addQuantity(bag.id, count);
      if (context.mounted) _showMessage(context, '$count paket eklendi.');
    } on Object catch (error) {
      if (context.mounted) {
        _showMessage(
          context,
          bagWriteErrorMessage(
            error,
            fallback: 'Paket eklenemedi. Tekrar dene.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(activeBusinessProvider);
    final todayBag = ref.watch(todayBagProvider);
    final orders = ref.watch(todayBusinessOrdersProvider);
    final earnings = ref.watch(monthlyEarningsProvider);
    final now = ref.watch(minuteClockProvider);
    final isOwner = ref.watch(isBusinessOwnerProvider);
    // Sahip olup kazanç yüklendi ve null döndüyse (GB003) kart gizlenir.
    final earningsHidden = earnings.hasValue && earnings.value == null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BusinessPanelHeader(
              businessName: business.value?.name ?? '',
              onSwitchToCustomer: () =>
                  ref.read(appModeProvider.notifier).switchToCustomer(),
              onScan: () => context.push(AppRoutes.businessScan),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(ref),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  children: [
                    todayBag.when(
                      loading: () => const SkeletonBox(height: 220),
                      error: (_, _) => ErrorRetry(
                        message: 'Bugünkü paket yüklenemedi.',
                        onRetry: () => ref.invalidate(todayBagProvider),
                      ),
                      data: (bag) => bag == null
                          ? NoBagCard(
                              onOpen: () =>
                                  context.push(AppRoutes.businessBagNew),
                            )
                          : TodayBagCard(
                              bag: bag,
                              now: now,
                              onEdit: () =>
                                  context.push(AppRoutes.businessBagEdit),
                              onAddQuantity: () =>
                                  _addQuantity(context, ref, bag),
                            ),
                    ),
                    const SizedBox(height: 24),
                    orders.when(
                      loading: () => const SkeletonBox(height: 160),
                      error: (_, _) => ErrorRetry(
                        message: 'Siparişler yüklenemedi.',
                        onRetry: () =>
                            ref.invalidate(todayBusinessOrdersProvider),
                      ),
                      data: (orders) => PendingPickupsSection(orders: orders),
                    ),
                    // Kazanç ve komisyon yalnızca sahibe: çalışan kartı hiç
                    // görmez (sunucu da GB003 / null döndürür).
                    if (isOwner && !earningsHidden) ...[
                      const SizedBox(height: 24),
                      EarningsCard(
                        earnings: earnings.value,
                        freeDaysLeft: business.value?.freeDaysLeft(now) ?? 0,
                        commissionRate: business.value?.commissionRate ?? 0,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
