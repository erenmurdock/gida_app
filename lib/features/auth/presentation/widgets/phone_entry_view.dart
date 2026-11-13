import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/phone_number.dart';
import '../../domain/auth_failure.dart';
import 'auth_scaffold.dart';
import 'phone_field.dart';

/// Telefon numarası adımı (+90 sabit): doğrulama, gönderme durumu ve hata
/// gösterimi burada; ne yapılacağı [onSubmit]'te. Giriş ve telefon değiştirme
/// akışları aynı görünümü kullanır.
class PhoneEntryView extends StatefulWidget {
  const PhoneEntryView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.submitLabel,
    required this.onSubmit,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final String submitLabel;
  final bool showBack;

  /// Geçerli numara E.164 ("+905321234567") olarak verilir. [AuthFailure]
  /// fırlatırsa mesajı alanın altında gösterilir.
  final Future<void> Function(String e164) onSubmit;

  @override
  State<PhoneEntryView> createState() => _PhoneEntryViewState();
}

class _PhoneEntryViewState extends State<PhoneEntryView> {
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
    try {
      await widget.onSubmit(PhoneNumber.toE164(digits));
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: widget.showBack,
      title: widget.title,
      subtitle: widget.subtitle,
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
              : Text(widget.submitLabel),
        ),
      ],
    );
  }
}
