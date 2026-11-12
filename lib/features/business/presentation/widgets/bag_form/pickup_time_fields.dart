import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../form_label.dart';

/// Teslim başlangıç ve bitiş saati (TimePicker) ve altında iş kurallarına
/// göre rezervasyon/iptal saatleri.
class PickupTimeFields extends StatelessWidget {
  const PickupTimeFields({
    super.key,
    required this.start,
    required this.end,
    required this.reservationDeadline,
    required this.cancellationDeadline,
    required this.onStartChanged,
    required this.onEndChanged,
    this.enabled = true,
    this.error,
  });

  /// Satış başladıysa `false` (saatler kilitli).
  final bool enabled;

  final DateTime start;
  final DateTime end;
  final DateTime reservationDeadline;
  final DateTime cancellationDeadline;
  final ValueChanged<TimeOfDay> onStartChanged;
  final ValueChanged<TimeOfDay> onEndChanged;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormLabel('Teslim saati'),
        Row(
          children: [
            Expanded(
              child: _TimeButton(
                label: 'Başlangıç',
                time: start,
                onChanged: enabled ? onStartChanged : null,
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                '–',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            Expanded(
              child: _TimeButton(
                label: 'Bitiş',
                time: end,
                onChanged: enabled ? onEndChanged : null,
              ),
            ),
          ],
        ),
        if (error case final error?)
          FormNote(error, isError: true)
        else
          FormNote(
            'Rezervasyon ${Formatters.timeWithLocative(reservationDeadline)} '
            'kapanır, ücretsiz iptal '
            '${Formatters.timeWithDative(cancellationDeadline)} kadar.',
          ),
      ],
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.label,
    required this.time,
    required this.onChanged,
  });

  final String label;
  final DateTime time;

  /// `null` = kilitli (düğme pasif).
  final ValueChanged<TimeOfDay>? onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(time),
      helpText: '$label saati',
      cancelText: 'Vazgeç',
      confirmText: 'Tamam',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) onChanged?.call(picked);
  }

  @override
  Widget build(BuildContext context) {
    final text = Formatters.time(time);
    return Semantics(
      button: true,
      label: '$label saati $text',
      excludeSemantics: true,
      child: OutlinedButton(
        onPressed: onChanged == null ? null : () => _pick(context),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size(44, 52),
          side: BorderSide(color: AppColors.divider.withValues(alpha: 0.4)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        child: Text(text),
      ),
    );
  }
}
