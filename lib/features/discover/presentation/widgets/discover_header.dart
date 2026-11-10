import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Konum bilgisi ve bildirim butonundan oluşan üst başlık.
class DiscoverHeader extends StatelessWidget {
  const DiscoverHeader({
    super.key,
    required this.locationName,
    required this.onLocationTap,
  });

  final String locationName;

  /// Konum seçimi sayfasını açar.
  final VoidCallback onLocationTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _LocationSelector(
            locationName: locationName,
            onTap: onLocationTap,
          ),
        ),
        const _NotificationButton(),
      ],
    );
  }
}

class _LocationSelector extends StatelessWidget {
  const _LocationSelector({required this.locationName, required this.onTap});

  final String locationName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: 'Konumun: $locationName. Konumu değiştir',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.mintLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Konumun',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            locationName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down,
                          color: AppColors.textPrimary,
                          size: 20,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: 'Bildirimler',
        // Bildirimler 2. aşamada eklenecek.
        onPressed: () {},
        iconSize: 22,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        icon: const Icon(
          Icons.notifications_none_rounded,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
