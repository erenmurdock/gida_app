import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/utils/phone_number.dart';
import '../../auth/domain/auth_failure.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../auth/presentation/widgets/phone_entry_view.dart';
import 'providers/user_providers.dart';

/// Telefon değiştirme 1. adım: yeni numara. Numaraya SMS kodu gider; numara
/// kod doğrulanana kadar değişmez.
class PhoneChangeScreen extends ConsumerWidget {
  const PhoneChangeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PhoneEntryView(
      showBack: true,
      title: 'Yeni numaran',
      subtitle: 'Yeni telefon numaranı gir, sana doğrulama kodu gönderelim.',
      submitLabel: 'Kod gönder',
      onSubmit: (e164) async {
        final current = ref.read(currentUserProvider).value?.phone ?? '';
        if (PhoneNumber.toE164(PhoneNumber.nationalDigits(current)) == e164) {
          throw const AuthFailure(AuthFailureKind.samePhone);
        }
        await ref.read(authRepositoryProvider).requestPhoneChange(e164);
        if (context.mounted) {
          context.push(AppRoutes.profilePhoneCode, extra: e164);
        }
      },
    );
  }
}
