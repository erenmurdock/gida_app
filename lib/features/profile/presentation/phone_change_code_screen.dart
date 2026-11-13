import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../auth/presentation/widgets/code_entry_view.dart';
import 'providers/user_providers.dart';

/// Telefon değiştirme 2. adım: yeni numaraya gelen 6 haneli kod. Başarıda
/// profil yeniden okunur ve Kişisel bilgiler'e dönülür.
class PhoneChangeCodeScreen extends ConsumerWidget {
  const PhoneChangeCodeScreen({super.key, required this.phone});

  /// Yeni numara, "+905321234567" (E.164).
  final String phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.read(authRepositoryProvider);
    return CodeEntryView(
      phone: phone,
      onResend: () => auth.requestPhoneChange(phone),
      onVerify: (code) async {
        // Ekranlar kapandıktan sonra `ref`/`context` kullanılamaz; önce al.
        final profile = ref.read(currentUserProvider.notifier);
        final messenger = ScaffoldMessenger.of(context);
        final router = GoRouter.of(context);
        await auth.verifyPhoneChange(phone, code);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Telefon numaran güncellendi.')),
          );
        // Kişisel bilgiler'e dön (kod ve numara ekranları yığından çıkar).
        // `go`, imperatif `pop`'tan farklı olarak sonraki router yenilemesinde
        // (profil okuması tetikler) eski konuma geri dönmez. Profil bundan
        // SONRA yeniden okunur.
        router.go(AppRoutes.profilePersonalInfo);
        // `users.telefon` sunucuda trigger'la zaten güncellendi.
        await profile.reload();
      },
    );
  }
}
