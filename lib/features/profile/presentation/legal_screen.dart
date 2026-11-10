import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/legal_text.dart';
import 'widgets/subpage_scaffold.dart';

/// KVKK aydınlatma metni ve kullanım koşulları (yer tutucu taslak).
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SubpageScaffold(
      title: 'KVKK ve kullanım koşulları',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          const _DraftNotice(),
          for (final document in legalDocuments) ...[
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(
                document.title,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final section in document.sections) ...[
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  section.title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              for (final paragraph in section.paragraphs)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    paragraph,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DraftNotice extends StatelessWidget {
  const _DraftNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.coralLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.danger, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Bu metin taslaktır, yayın öncesinde hukuki olarak '
              'hazırlanacaktır.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.onSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
