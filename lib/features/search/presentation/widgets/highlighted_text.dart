import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/turkish_text.dart';

/// Aranan kelimeleri kalın gösteren tek satırlık metin.
class HighlightedText extends StatelessWidget {
  const HighlightedText({
    super.key,
    required this.text,
    required this.query,
    this.style,
  });

  final String text;
  final String query;
  final TextStyle? style;

  /// Metni (parça, vurgulu mu) listesine böler.
  static List<(String, bool)> segments(String text, String query) {
    final result = <(String, bool)>[];
    var cursor = 0;
    for (final (start, end) in TurkishText.matches(text, query)) {
      if (start > cursor) result.add((text.substring(cursor, start), false));
      result.add((text.substring(start, end), true));
      cursor = end;
    }
    if (cursor < text.length) result.add((text.substring(cursor), false));
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          for (final (part, highlighted) in segments(text, query))
            TextSpan(
              text: part,
              style: highlighted
                  ? const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    )
                  : null,
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}
