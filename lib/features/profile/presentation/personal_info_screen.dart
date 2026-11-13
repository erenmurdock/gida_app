import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/widgets/error_retry.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../domain/account_deletion_exception.dart';
import 'providers/user_providers.dart';
import 'widgets/danger_text_button.dart';
import 'widgets/delete_account_dialog.dart';
import 'widgets/personal_info_form.dart';
import 'widgets/subpage_scaffold.dart';

/// Kişisel bilgiler ve hesap silme (Apple hesap silmeyi zorunlu tutar).
class PersonalInfoScreen extends ConsumerWidget {
  const PersonalInfoScreen({super.key});

  void _showMessage(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    PersonalInfo info,
  ) async {
    try {
      await ref
          .read(currentUserProvider.notifier)
          .updateProfile(
            fullName: info.fullName,
            phone: info.phone,
            email: info.email,
          );
      if (context.mounted) _showMessage(context, 'Bilgilerin kaydedildi.');
    } on Object {
      if (context.mounted) {
        _showMessage(context, 'Bilgilerin kaydedilemedi. Tekrar dene.');
      }
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    if (!await showDeleteAccountDialog(context)) return;
    try {
      await ref.read(currentUserProvider.notifier).deleteAccount();
      if (!context.mounted) return;
      _showMessage(context, 'Hesabın silindi.');
      // Supabase'de oturum kapandı; router giriş ekranına yönlendirir.
      context.go(AppRoutes.profile);
    } on AccountDeletionException catch (error) {
      if (context.mounted) _showMessage(context, error.message);
    } on Object {
      if (context.mounted) {
        _showMessage(context, 'Hesabın silinemedi. Tekrar dene.');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final supabaseMode = ref.watch(isSupabaseModeProvider);

    return SubpageScaffold(
      title: 'Kişisel bilgiler',
      body: user.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: ErrorRetry(
            message: 'Bilgilerin yüklenemedi.',
            onRetry: () => ref.invalidate(currentUserProvider),
          ),
        ),
        data: (user) => user == null
            ? const Center(child: Text('Oturum açık değil.'))
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  PersonalInfoForm(
                    user: user,
                    readOnlyContact: supabaseMode,
                    onChangePhone: supabaseMode
                        ? () => context.push(AppRoutes.profilePhone)
                        : null,
                    onSave: (info) => _save(context, ref, info),
                  ),
                  const SizedBox(height: 32),
                  DangerTextButton(
                    label: 'Hesabımı sil',
                    onPressed: () => _deleteAccount(context, ref),
                  ),
                ],
              ),
      ),
    );
  }
}
