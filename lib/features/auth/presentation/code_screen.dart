import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/phone_number.dart';
import '../domain/auth_failure.dart';
import 'providers/auth_providers.dart';
import 'widgets/auth_error_text.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/code_field.dart';
import 'widgets/resend_button.dart';

/// Giriş 2. adım: SMS ile gelen 6 haneli kod. Doğrulama başarılı olunca oturum
/// açılır; yönlendirmeyi router yapar.
class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({super.key, required this.phone});

  /// "+905321234567" (E.164).
  final String phone;

  static const resendSeconds = 60;

  @override
  ConsumerState<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends ConsumerState<CodeScreen> {
  final _controller = TextEditingController();
  Timer? _timer;
  int _secondsLeft = CodeScreen.resendSeconds;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    _secondsLeft = CodeScreen.resendSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft <= 1) timer.cancel();
      setState(() => _secondsLeft--);
    });
  }

  Future<void> _verify(String code) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).verifyOtp(widget.phone, code);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      _controller.clear();
      setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendOtp(widget.phone);
      if (mounted) _startCountdown();
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      title: 'Kodu gir',
      subtitle:
          '${PhoneNumber.display(widget.phone)} numarasına 6 haneli bir kod '
          'gönderdik.',
      children: [
        CodeField(
          controller: _controller,
          enabled: !_busy,
          onCompleted: _verify,
        ),
        AuthErrorText(_error),
        const SizedBox(height: 12),
        if (_busy)
          const Center(
            child: SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
          )
        else
          ResendButton(secondsLeft: _secondsLeft, onPressed: _resend),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          child: const Text('Numarayı değiştir'),
        ),
      ],
    );
  }
}
