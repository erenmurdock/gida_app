import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../profile/presentation/providers/location_preference_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/map_launcher.dart';
import '../../../core/widgets/error_retry.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../orders/presentation/checkout_sheet.dart';
import '../../orders/presentation/order_error_message.dart';
import '../domain/bag.dart';
import 'providers/bag_providers.dart';
import 'widgets/bag_contents_section.dart';
import 'widgets/bag_hero_header.dart';
import 'widgets/bag_not_found.dart';
import 'widgets/bag_price_bar.dart';
import 'widgets/business_info_row.dart';
import 'widgets/cancellation_note.dart';
import 'widgets/pickup_info_card.dart';
import 'widgets/surprise_notice.dart';

/// Paket detay ekranı (tasarım: design/paket_detay.png).
/// Alt navigasyon barının üzerinde tam ekran açılır.
class BagDetailScreen extends ConsumerWidget {
  const BagDetailScreen({super.key, required this.bagId});

  final String bagId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bag = ref.watch(bagByIdProvider(bagId));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: bag.when(
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(
          appBar: AppBar(),
          body: Center(
            child: ErrorRetry(
              message: 'Paket yüklenemedi.',
              onRetry: () => ref.invalidate(bagByIdProvider(bagId)),
            ),
          ),
        ),
        data: (bag) => bag == null
            ? const BagNotFound()
            : _BagDetailView(
                bag: bag,
                now: ref.watch(minuteClockProvider),
                distanceKm: ref.watch(distanceKmProvider(bag.location)),
                orderingAvailable: !ref.watch(isSupabaseModeProvider),
              ),
      ),
    );
  }
}

class _BagDetailView extends StatelessWidget {
  const _BagDetailView({
    required this.bag,
    required this.now,
    required this.distanceKm,
    required this.orderingAvailable,
  });

  final Bag bag;
  final DateTime now;
  final double distanceKm;

  /// Supabase modunda sipariş sistemi henüz yok; rezerve edilemez.
  final bool orderingAvailable;

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Yakında')));
  }

  /// Ödeme özetini açar; sipariş oluşursa detayın yerine onay ekranı gelir.
  Future<void> _reserve(BuildContext context) async {
    if (!orderingAvailable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(orderingSoonMessage)));
      return;
    }
    final order = await showCheckoutSheet(context, bag: bag);
    if (order != null && context.mounted) {
      context.pushReplacement(AppRoutes.order(order.id));
    }
  }

  Future<void> _openDirections(BuildContext context) async {
    final opened = await MapLauncher.openLocation(
      latitude: bag.latitude,
      longitude: bag.longitude,
      label: bag.businessName,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harita uygulaması açılamadı.')),
      );
    }
  }

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.discover);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: BagPriceBar(
        bag: bag,
        now: now,
        onReserve: () => _reserve(context),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BagHeroHeader(
              bag: bag,
              onBack: () => _back(context),
              onShare: () => _showComingSoon(context),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BusinessInfoRow(bag: bag),
                  const SizedBox(height: 20),
                  PickupInfoCard(
                    pickupLabel: 'Teslim alma',
                    pickupWindow: Formatters.pickupWindow(
                      bag.pickupStart,
                      bag.pickupEnd,
                      now: now,
                    ),
                    addressLabel: 'Adres · ${Formatters.distance(distanceKm)}',
                    address: bag.address,
                    onDirections: () => _openDirections(context),
                  ),
                  const SizedBox(height: 24),
                  BagContentsSection(description: bag.description),
                  const SizedBox(height: 16),
                  const SurpriseNotice(),
                  const SizedBox(height: 20),
                  CancellationNote(bag: bag, now: now),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
