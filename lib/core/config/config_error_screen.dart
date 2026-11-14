import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/empty_state.dart';
import 'app_config.dart';

/// Release'de yapılandırma eksik/yanlışsa açılışta gösterilen ekran.
/// Yalnızca değişken adları yazılır; değerler asla gösterilmez ya da loglanmaz.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key, required this.issues});

  final List<ConfigIssue> issues;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gıda App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: ConfigErrorScreen(issues: issues),
    );
  }
}

class ConfigErrorScreen extends StatelessWidget {
  const ConfigErrorScreen({super.key, required this.issues});

  final List<ConfigIssue> issues;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmptyState(
                  icon: Icons.settings_suggest_outlined,
                  title: 'Uygulama yapılandırması eksik',
                  message:
                      'Bu sürüm doğru yapılandırmayla derlenmemiş. '
                      'Lütfen uygulamayı güncelle ya da destek ekibine bildir.',
                  iconColor: AppColors.danger,
                  iconBackground: AppColors.coralLight,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final issue in issues)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${issue.variable}: ${issue.message}',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
