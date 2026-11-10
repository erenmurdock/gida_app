import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'view_mode_toggle.dart';

/// Solda "5 paket bulundu", sağda Liste/Harita seçici.
class ResultsHeader extends StatelessWidget {
  const ResultsHeader({
    super.key,
    required this.count,
    required this.mode,
    required this.onModeChanged,
  });

  final int count;
  final SearchViewMode mode;
  final ValueChanged<SearchViewMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$count paket',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const TextSpan(
                  text: ' bulundu',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
            style: style,
          ),
        ),
        ViewModeToggle(mode: mode, onChanged: onModeChanged),
      ],
    );
  }
}
