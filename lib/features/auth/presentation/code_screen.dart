import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/auth_providers.dart';
import 'widgets/code_entry_view.dart';

/// Giriş 2. adım: SMS ile gelen 6 haneli kod. Doğrulama başarılı olunca oturum
/// açılır; yönlendirmeyi router yapar.
class CodeScreen extends ConsumerWidget {
  const CodeScreen({super.key, required this.phone});

  /// "+905321234567" (E.164).
  final String phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.read(authRepositoryProvider);
    return CodeEntryView(
      phone: phone,
      onVerify: (code) => auth.verifyOtp(phone, code),
      onResend: () => auth.sendOtp(phone),
    );
  }
}
