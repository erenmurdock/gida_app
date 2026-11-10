import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/search_providers.dart';

/// Arama kutusu: odaklanınca 2px nane çerçeve, yazı varken temizle (×).
/// Yazılanlar 300ms durunca aramaya uygulanır. Kendiliğinden odaklanmaz.
class SearchBox extends ConsumerStatefulWidget {
  const SearchBox({super.key});

  static const debounce = Duration(milliseconds: 300);

  @override
  ConsumerState<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends ConsumerState<SearchBox> {
  late final TextEditingController _controller;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(searchFiltersProvider).query,
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      SearchBox.debounce,
      () => ref.read(searchFiltersProvider.notifier).setQuery(text),
    );
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    ref.read(searchFiltersProvider.notifier).setQuery('');
  }

  static OutlineInputBorder _border(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    // Dışarıdan temizlenince ("Filtreleri temizle") kutuyu da eşitle.
    ref.listen(searchFiltersProvider.select((f) => f.query), (_, query) {
      if (query != _controller.text && !(_debounce?.isActive ?? false)) {
        _controller.text = query;
      }
    });

    return TextField(
      controller: _controller,
      onChanged: _onChanged,
      // Kutunun dışına dokununca klavye kapansın.
      onTapOutside: (_) => FocusScope.of(context).unfocus(),
      textInputAction: TextInputAction.search,
      style: Theme.of(context).textTheme.bodyLarge,
      decoration: InputDecoration(
        hintText: 'Fırın, pastane veya yemek ara',
        hintStyle: Theme.of(context).textTheme.bodyLarge
            ?.copyWith(color: AppColors.textSecondary),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        prefixIcon: const Icon(Icons.search, color: AppColors.textPrimary),
        suffixIcon: ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Temizle',
                  onPressed: _clear,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  icon: Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: AppColors.neutralLight,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      size: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
        ),
        enabledBorder: _border(AppColors.divider.withValues(alpha: 0.3), 1),
        focusedBorder: _border(AppColors.primary, 2),
      ),
    );
  }
}
