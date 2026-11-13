import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/geo.dart';
import '../../../core/widgets/empty_state.dart';
import '../../bag/domain/bag_category.dart';
import '../../profile/presentation/providers/location_preference_providers.dart';
import '../../profile/presentation/providers/user_providers.dart';
import '../../profile/presentation/widgets/subpage_scaffold.dart';
import '../domain/application_exception.dart';
import '../domain/business_application.dart';
import '../domain/business_validators.dart';
import 'providers/business_providers.dart';
import 'widgets/application/business_info_step.dart';
import 'widgets/application/confirm_step.dart';
import 'widgets/application/owner_payment_step.dart';
import 'widgets/application/step_indicator.dart';

/// İşletme başvurusu (3 adım). Gönderilince "Başvurun alındı".
class BusinessApplicationScreen extends ConsumerStatefulWidget {
  const BusinessApplicationScreen({super.key});

  static const steps = ['İşletme', 'Yetkili ve ödeme', 'Onay'];

  @override
  ConsumerState<BusinessApplicationScreen> createState() =>
      _BusinessApplicationScreenState();
}

class _BusinessApplicationScreenState
    extends ConsumerState<BusinessApplicationScreen> {
  final _formKeys = [GlobalKey<FormState>(), GlobalKey<FormState>()];
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _ownerName = TextEditingController();
  final _taxNumber = TextEditingController();
  final _iban = TextEditingController();

  int _step = 0;
  BagCategory? _category;
  String? _categoryError;
  late GeoPoint _location = ref.read(activeLocationProvider);
  bool _accepted = false;
  bool _submitting = false;
  bool _submitted = false;
  String? _error;

  /// Sunucunun (GB005) reddettiği alanlar; kullanıcı alanı değiştirince silinir.
  final Map<ApplicationField, String> _fieldErrors = {};

  void _fieldEdited(ApplicationField field) {
    if (_fieldErrors.containsKey(field)) {
      setState(() => _fieldErrors.remove(field));
    }
  }

  @override
  void initState() {
    super.initState();
    // Kullanıcının adı yetkili olarak önerilir.
    _ownerName.text = ref.read(currentUserProvider).value?.fullName ?? '';
  }

  @override
  void dispose() {
    for (final controller in [_name, _address, _ownerName, _taxNumber, _iban]) {
      controller.dispose();
    }
    super.dispose();
  }

  BusinessApplication get _application => BusinessApplication(
    name: _name.text.trim(),
    category: _category ?? BagCategory.firin,
    address: _address.text.trim(),
    location: _location,
    ownerName: _ownerName.text.trim(),
    taxNumber: _taxNumber.text.trim(),
    iban: BusinessValidators.normalizeIban(_iban.text),
  );

  void _next() {
    FocusScope.of(context).unfocus();
    final valid = _formKeys[_step].currentState!.validate();
    if (_step == 0) {
      setState(
        () => _categoryError = _category == null ? 'Kategori seç.' : null,
      );
      if (_category == null) return;
    }
    if (valid) setState(() => _step++);
  }

  void _back() => setState(() => _step--);

  Future<void> _submit() async {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(businessRepositoryProvider).apply(user.id, _application);
      if (mounted) setState(() => _submitted = true);
    } on ApplicationFieldException catch (e) {
      // Sunucu bir alanı reddetti: o adıma dön, alanın altında göster.
      if (mounted) {
        setState(() {
          _step = e.field.step;
          if (e.field == ApplicationField.category) {
            _categoryError = e.message;
          } else {
            _fieldErrors[e.field] = e.message;
          }
        });
      }
    } on ApplicationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object {
      if (mounted) {
        setState(() => _error = 'Başvurun gönderilemedi. Tekrar dene.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) {
      return SubpageScaffold(
        title: 'İşletme başvurusu',
        body: Center(
          child: SingleChildScrollView(
            child: EmptyState(
              icon: Icons.check_circle_outline,
              title: 'Başvurun alındı',
              message:
                  'Bilgilerini inceliyoruz. Onaylanınca Profil\'den işletme '
                  'moduna geçebilirsin.',
              actionLabel: 'Profil\'e dön',
              onAction: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.profile),
            ),
          ),
        ),
      );
    }

    return SubpageScaffold(
      title: 'İşletme başvurusu',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          StepIndicator(steps: BusinessApplicationScreen.steps, current: _step),
          const SizedBox(height: 24),
          switch (_step) {
            0 => Form(
              key: _formKeys[0],
              child: BusinessInfoStep(
                name: _name,
                address: _address,
                category: _category,
                onCategoryChanged: (value) => setState(() {
                  _category = value;
                  _categoryError = null;
                }),
                categoryError: _categoryError,
                location: _location,
                onLocationChanged: (value) => setState(() => _location = value),
                fieldErrors: _fieldErrors,
                onFieldEdited: _fieldEdited,
              ),
            ),
            1 => Form(
              key: _formKeys[1],
              child: OwnerPaymentStep(
                ownerName: _ownerName,
                taxNumber: _taxNumber,
                iban: _iban,
                fieldErrors: _fieldErrors,
                onFieldEdited: _fieldEdited,
              ),
            ),
            _ => ConfirmStep(
              application: _application,
              accepted: _accepted,
              onAcceptedChanged: (value) => setState(() => _accepted = value),
            ),
          },
        ],
      ),
      bottom: _ApplicationActions(
        step: _step,
        canSubmit: _accepted && !_submitting,
        submitting: _submitting,
        error: _error,
        onBack: _back,
        onNext: _next,
        onSubmit: _submit,
      ),
    );
  }
}

class _ApplicationActions extends StatelessWidget {
  const _ApplicationActions({
    required this.step,
    required this.canSubmit,
    required this.submitting,
    required this.error,
    required this.onBack,
    required this.onNext,
    required this.onSubmit,
  });

  final int step;
  final bool canSubmit;
  final bool submitting;
  final String? error;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final isLast = step == BusinessApplicationScreen.steps.length - 1;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  error,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.danger),
                ),
              ),
            Row(
              children: [
                if (step > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: submitting ? null : onBack,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Geri'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: isLast ? (canSubmit ? onSubmit : null) : onNext,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 52),
                    ),
                    child: submitting
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isLast ? 'Başvuruyu gönder' : 'Devam'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
