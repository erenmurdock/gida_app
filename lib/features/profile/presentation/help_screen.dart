import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/faq.dart';
import 'widgets/contact_section.dart';
import 'widgets/settings_group.dart';
import 'widgets/subpage_scaffold.dart';

/// Yardım ve sık sorulanlar: açılır-kapanır sorular.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SubpageScaffold(
      title: 'Yardım ve sık sorulanlar',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          SettingsGroup(
            children: [for (final item in faqItems) _FaqTile(item: item)],
          ),
          const SizedBox(height: 24),
          const ContactSection(),
        ],
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.item});

  final FaqItem item;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ExpansionTile(
      minTileHeight: 52,
      shape: const Border(),
      collapsedShape: const Border(),
      iconColor: AppColors.primary,
      collapsedIconColor: AppColors.inactive,
      textColor: AppColors.textPrimary,
      collapsedTextColor: AppColors.textPrimary,
      expandedAlignment: Alignment.centerLeft,
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: Text(
        item.question,
        style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      children: [
        Text(
          item.answer,
          style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
