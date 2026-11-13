import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import 'providers/auth_providers.dart';
import 'widgets/phone_entry_view.dart';

/// Giriş 1. adım: cep telefonu numarası (+90 sabit).
class PhoneScreen extends ConsumerWidget {
  const PhoneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PhoneEntryView(
      title: 'Hoş geldin',
      subtitle: 'Telefon numaranı gir, sana doğrulama kodu gönderelim.',
      submitLabel: 'Kod gönder',
      onSubmit: (e164) async {
        await ref.read(authRepositoryProvider).sendOtp(e164);
        if (context.mounted) context.push(AppRoutes.loginCode, extra: e164);
      },
    );
  }
}
