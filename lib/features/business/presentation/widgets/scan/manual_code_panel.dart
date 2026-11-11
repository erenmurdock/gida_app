import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import 'pickup_code_input.dart';

/// Alttaki beyaz panel: "QR okunmuyor mu? Kodu elle gir", 6 rakam kutusu
/// ve "Kodu doğrula" (6 hane dolmadan pasif). Hata/uyarı kutusu [alert]
/// olarak en üstte gösterilir.
class ManualCodePanel extends StatelessWidget {
  const ManualCodePanel({
    super.key,
    required this.controller,
    required this.onVerify,
    required this.verifying,
    this.alert,
  });

  final TextEditingController controller;
  final ValueChanged<String> onVerify;
  final bool verifying;
  final Widget? alert;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (alert != null) ...[alert!, const SizedBox(height: 14)],
              Text(
                'QR okunmuyor mu? Kodu elle gir',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              PickupCodeInput(
                controller: controller,
                enabled: !verifying,
                onSubmitted: onVerify,
              ),
              const SizedBox(height: 14),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) {
                  final ready = value.text.length == PickupCodeInput.length;
                  return FilledButton(
                    onPressed: ready && !verifying
                        ? () => onVerify(value.text)
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: verifying
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Text('Kodu doğrula'),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
