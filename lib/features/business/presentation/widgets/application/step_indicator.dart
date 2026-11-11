import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Üstteki adım göstergesi: numaralı daireler ve etiketler. Geçilen adımlar
/// tikli, şu anki adım dolu nane yeşili.
class StepIndicator extends StatelessWidget {
  const StepIndicator({super.key, required this.steps, required this.current});

  final List<String> steps;

  /// 0'dan başlar.
  final int current;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: 'Adım ${current + 1} / ${steps.length}: ${steps[current]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (final (index, label) in steps.indexed) ...[
            if (index > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.only(bottom: 18),
                  color: index <= current
                      ? AppColors.primary
                      : AppColors.divider.withValues(alpha: 0.4),
                ),
              ),
            Column(
              children: [
                _StepDot(
                  number: index + 1,
                  done: index < current,
                  active: index == current,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(
                    color: index <= current
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontWeight: index == current
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.number,
    required this.done,
    required this.active,
  });

  final int number;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final filled = done || active;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? AppColors.primary : AppColors.surface,
        shape: BoxShape.circle,
        border: filled
            ? null
            : Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
      ),
      child: done
          ? const Icon(Icons.check, size: 16, color: AppColors.onPrimary)
          : Text(
              '$number',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: filled ? AppColors.onPrimary : AppColors.textSecondary,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}
