import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/form_decoration.dart';
import '../../profile/domain/profile_validators.dart';
import '../../profile/presentation/providers/user_providers.dart';
import 'providers/auth_providers.dart';
import 'widgets/auth_error_text.dart';
import 'widgets/auth_scaffold.dart';

/// İlk girişte `users.ad` boşsa: "Adın ne?". Kaydedince router uygulamaya alır.
class NameScreen extends ConsumerStatefulWidget {
  const NameScreen({super.key});

  @override
  ConsumerState<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends ConsumerState<NameScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final current = ref.read(currentUserProvider).value;
    try {
      await ref
          .read(currentUserProvider.notifier)
          .updateProfile(
            fullName: _controller.text.trim().replaceAll(RegExp(r'\s+'), ' '),
            phone: current?.phone ?? '',
            email: current?.email ?? '',
          );
    } on Object {
      if (mounted) setState(() => _error = 'Kaydedilemedi. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Adın ne?',
      subtitle: 'Siparişlerinde işletmeler seni bu adla görecek.',
      children: [
        Form(
          key: _formKey,
          child: TextFormField(
            controller: _controller,
            enabled: !_saving,
            autofocus: true,
            decoration: filledInputDecoration(label: 'Ad soyad'),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.name],
            validator: ProfileValidators.fullName,
            onFieldSubmitted: (_) => _submit(),
          ),
        ),
        AuthErrorText(_error),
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
              : const Text('Devam et'),
        ),
        TextButton(
          onPressed: _saving
              ? null
              : () => ref.read(authRepositoryProvider).signOut(),
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          child: const Text('Çıkış yap'),
        ),
      ],
    );
  }
}
