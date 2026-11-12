import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/phone_number.dart';
import '../domain/auth_failure.dart';
import 'providers/auth_providers.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/phone_field.dart';

/// Giriş 1. adım: cep telefonu numarası (+90 sabit).
class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  final _controller = TextEditingController();
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    final digits = PhoneNumber.nationalDigits(_controller.text);
    if (!PhoneNumber.isValidNational(digits)) {
      setState(() => _error = 'Geçerli bir cep telefonu gir (5XX XXX XX XX).');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _sending = true;
    });
    final e164 = PhoneNumber.toE164(digits);
    try {
      await ref.read(authRepositoryProvider).sendOtp(e164);
      if (mounted) context.push(AppRoutes.loginCode, extra: e164);
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Hoş geldin',
      subtitle: 'Telefon numaranı gir, sana doğrulama kodu gönderelim.',
      children: [
        PhoneField(
          controller: _controller,
          enabled: !_sending,
          errorText: _error,
          onSubmitted: _submit,
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _sending ? null : _submit,
          style: FilledButton.styleFrom(minimumSize: const Size(44, 52)),
          child: _sending
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.onPrimary,
                  ),
                )
              : const Text('Kod gönder'),
        ),
      ],
    );
  }
}
