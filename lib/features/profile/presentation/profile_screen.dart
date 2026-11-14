import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_retry.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../orders/presentation/providers/order_providers.dart';
import 'providers/location_preference_providers.dart';
import 'providers/user_providers.dart';
import 'widgets/business_entry_card.dart';
import 'widgets/danger_text_button.dart';
import 'widgets/impact_summary_row.dart';
import 'widgets/profile_header.dart';
import 'widgets/settings_group.dart';
import 'widgets/settings_tile.dart';

/// Profil sekmesi (tasarım: design/profil.png).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: user.when(
          loading: () => const _ProfileBody(header: ProfileHeaderSkeleton()),
          error: (_, _) => Center(
            child: ErrorRetry(
              message: 'Profil yüklenemedi.',
              onRetry: () => ref.invalidate(currentUserProvider),
            ),
          ),
          data: (user) => user == null
              ? const _SignedOut()
              : _ProfileBody(
                  header: ProfileHeader(
                    user: user,
                    onEdit: () => context.push(AppRoutes.profilePersonalInfo),
                  ),
                ),
        ),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.header});

  final Widget header;

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Çıkış yapılsın mı?',
      content: const Text(
        'Tekrar giriş yapana kadar siparişlerini göremezsin.',
      ),
      confirmLabel: 'Çıkış yap',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    void showMessage(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

    if (!ref.read(isSupabaseModeProvider)) {
      // Mock modda tek sabit kullanıcı vardır; oturum kapatılmaz.
      showMessage('Giriş özelliği henüz yok; çıkış yakında eklenecek.');
      return;
    }
    try {
      // Oturum kapanınca router giriş ekranına yönlendirir.
      await ref.read(authRepositoryProvider).signOut();
    } on Object {
      showMessage('Çıkış yapılamadı. Tekrar dene.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last4 = ref.watch(paymentServiceProvider).savedMethod.last4;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        header,
        const SizedBox(height: 18),
        const ImpactSummaryRow(),
        const SizedBox(height: 14),
        const BusinessEntryCard(),
        const SizedBox(height: 22),
        SettingsGroup(
          title: 'Hesap',
          children: [
            SettingsTile(
              icon: Icons.person_outline,
              title: 'Kişisel bilgiler',
              onTap: () => context.push(AppRoutes.profilePersonalInfo),
            ),
            // Gerçek ödeme gelene kadar yalnızca mock modda (Supabase'de kart
            // yönetimi yok).
            if (!ref.watch(isSupabaseModeProvider))
              SettingsTile(
                icon: Icons.credit_card_outlined,
                title: 'Ödeme yöntemleri',
                value: '•••• $last4',
                onTap: () => context.push(AppRoutes.profilePayment),
              ),
            SettingsTile(
              icon: Icons.location_on_outlined,
              title: 'Konum',
              value: ref.watch(locationLabelProvider),
              onTap: () => context.push(AppRoutes.profileLocation),
            ),
            SettingsTile(
              icon: Icons.notifications_none_rounded,
              title: 'Bildirimler',
              onTap: () => context.push(AppRoutes.profileNotifications),
            ),
          ],
        ),
        const SizedBox(height: 22),
        SettingsGroup(
          title: 'Destek ve yasal',
          children: [
            SettingsTile(
              icon: Icons.help_outline,
              title: 'Yardım ve sık sorulanlar',
              onTap: () => context.push(AppRoutes.profileHelp),
            ),
            SettingsTile(
              icon: Icons.shield_outlined,
              title: 'KVKK ve kullanım koşulları',
              onTap: () => context.push(AppRoutes.profileLegal),
            ),
          ],
        ),
        const SizedBox(height: 20),
        DangerTextButton(
          label: 'Çıkış yap',
          onPressed: () => _signOut(context, ref),
        ),
      ],
    );
  }
}

/// Hesap silindikten sonra (giriş ekranı gelene kadar).
class _SignedOut extends StatelessWidget {
  const _SignedOut();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SingleChildScrollView(
        child: EmptyState(
          icon: Icons.person_off_outlined,
          title: 'Oturum açık değil',
          message: 'Devam etmek için giriş yapman gerekiyor.',
        ),
      ),
    );
  }
}
