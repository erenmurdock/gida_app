import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/skeleton_box.dart';
import '../../../business/presentation/providers/app_mode_providers.dart';
import '../../../business/presentation/providers/business_providers.dart';
import 'business_owner_card.dart';

/// Profil'deki işletme kartı: başvuru, inceleniyor veya işletme moduna geç.
class BusinessEntryCard extends ConsumerWidget {
  const BusinessEntryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(businessEntryProvider);

    return switch (entry.value) {
      null when entry.isLoading => const SkeletonBox(height: 72),
      ApprovedBusiness(:final business) => BusinessOwnerCard(
        icon: Icons.swap_horiz,
        title: 'İşletme moduna geç',
        subtitle: business.name,
        // Router moda bakıp işletme paneline yönlendirir.
        onTap: () =>
            ref.read(appModeProvider.notifier).switchToBusiness(business.id),
      ),
      PendingBusiness(:final business) => BusinessOwnerCard(
        icon: Icons.hourglass_top_rounded,
        title: 'Başvurun inceleniyor',
        subtitle: '${business.name} onaylanınca işletme moduna geçebilirsin.',
        onTap: null,
      ),
      // Başvuru yok, reddedildi veya yüklenemedi: başvuru yapılabilir.
      _ => BusinessOwnerCard(
        title: 'İşletme sahibi misin?',
        subtitle: 'Artan ürünlerini sat, israfı azalt',
        onTap: () => context.push(AppRoutes.businessApply),
      ),
    };
  }
}
