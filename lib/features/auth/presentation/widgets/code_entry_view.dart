import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/phone_number.dart';
import '../../domain/auth_failure.dart';
import 'auth_error_text.dart';
import 'auth_scaffold.dart';
import 'code_field.dart';
import 'resend_button.dart';

/// SMS kodu adımı: 6 haneli kod alanı, 60 sn yeniden gönderme geri sayımı ve
/// hata gösterimi burada; doğrulama ve yeniden gönderme çağıranın işi. Giriş
/// ve telefon değiştirme akışları aynı görünümü kullanır.
class CodeEntryView extends StatefulWidget {
  const CodeEntryView({
    super.key,
    required this.phone,
    required this.onVerify,
    required this.onResend,
  });

  /// "+905321234567" (E.164).
  final String phone;

  /// [AuthFailure] fırlatırsa mesaj gösterilir ve alan temizlenir.
  final Future<void> Function(String code) onVerify;

  /// [AuthFailure] fırlatırsa mesaj gösterilir, geri sayım yeniden başlamaz.
  final Future<void> Function() onResend;

  static const resendSeconds = 60;

  @override
  State<CodeEntryView> createState() => _CodeEntryViewState();
}

class _CodeEntryViewState extends State<CodeEntryView> {
  final _controller = TextEditingController();
  Timer? _timer;
  int _secondsLeft = CodeEntryView.resendSeconds;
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
    _secondsLeft = CodeEntryView.resendSeconds;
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
      await widget.onVerify(code);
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
      await widget.onResend();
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
