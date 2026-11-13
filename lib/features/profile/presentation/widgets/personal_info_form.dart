import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/form_decoration.dart';
import '../../domain/app_user.dart';
import '../../domain/profile_validators.dart';

/// Formdan çıkan, doğrulanmış ve telefonu normalize edilmiş bilgiler.
typedef PersonalInfo = ({String fullName, String phone, String email});

/// Ad soyad, telefon, e-posta alanları ve "Kaydet" butonu.
class PersonalInfoForm extends StatefulWidget {
  const PersonalInfoForm({
    super.key,
    required this.user,
    required this.onSave,
    this.readOnlyContact = false,
    this.onChangePhone,
  });

  final AppUser user;

  /// Telefon ve e-posta bu formda düzenlenemez (Supabase modunda; telefon
  /// SMS doğrulamalı ayrı akışla değişir, e-posta değişmez). Boş e-posta
  /// alanı gizlenir.
  final bool readOnlyContact;

  /// Verilirse telefon alanının altında "Numarayı değiştir" bağlantısı çıkar.
  final VoidCallback? onChangePhone;

  /// Kaydetme sürerken buton döner; hata olursa çağıran mesaj gösterir.
  final Future<void> Function(PersonalInfo info) onSave;

  @override
  State<PersonalInfoForm> createState() => _PersonalInfoFormState();
}

class _PersonalInfoFormState extends State<PersonalInfoForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.fullName);
  late final _phone = TextEditingController(text: widget.user.phone);
  late final _email = TextEditingController(text: widget.user.email);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSave((
        fullName: _name.text.trim().replaceAll(RegExp(r'\s+'), ' '),
        phone: widget.readOnlyContact
            ? widget.user.phone
            : ProfileValidators.normalizePhone(_phone.text)!,
        email: widget.readOnlyContact ? widget.user.email : _email.text.trim(),
      ));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _name,
            decoration: filledInputDecoration(label: 'Ad soyad'),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: ProfileValidators.fullName,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            decoration: filledInputDecoration(
              label: 'Telefon',
              hint: '05xx xxx xx xx',
            ),
            enabled: !widget.readOnlyContact,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[\d\s()+\-]')),
            ],
            validator: widget.readOnlyContact ? null : ProfileValidators.phone,
          ),
          if (widget.onChangePhone != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.onChangePhone,
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                child: const Text('Numarayı değiştir'),
              ),
            ),
          if (!widget.readOnlyContact || widget.user.email.isNotEmpty) ...[
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              enabled: !widget.readOnlyContact,
              decoration: filledInputDecoration(label: 'E-posta'),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              validator: widget.readOnlyContact
                  ? null
                  : ProfileValidators.email,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _submit,
            style: FilledButton.styleFrom(minimumSize: const Size(44, 52)),
            child: _saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.onPrimary,
                    ),
                  )
                : const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}
