import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Alttaki sabit bar: bildirim notu ve yayınla/kaydet butonu.
class PublishBar extends StatelessWidget {
  const PublishBar({
    super.key,
    required this.label,
    required this.onPressed,
    this.note,
    this.loading = false,
  });

  final String label;
  final String? note;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (note case final note?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    note,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              FilledButton(
                onPressed: loading ? null : onPressed,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                child: loading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
