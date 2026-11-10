import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';

/// Paket bulunamadığında (silinmiş / yanlış bağlantı) gösterilir.
class BagNotFound extends StatelessWidget {
  const BagNotFound({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Bu paket artık satışta değil.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go(AppRoutes.discover),
                style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
                child: const Text('Keşfet\'e dön'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
