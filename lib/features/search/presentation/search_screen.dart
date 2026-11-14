import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_retry.dart';
import '../../bag/presentation/providers/bag_providers.dart';
import 'providers/search_providers.dart';
import 'widgets/category_grid.dart';
import 'widgets/filter_button.dart';
import 'widgets/filter_sheet.dart';
import 'widgets/quick_filter_chips.dart';
import 'widgets/results_header.dart';
import 'widgets/search_box.dart';
import 'widgets/search_map_view.dart';
import 'widgets/search_results_list.dart';
import 'widgets/view_mode_toggle.dart';

/// Ara sekmesi (tasarım: design/ara_liste.png, design/ara_harita.png).
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  static const _gutter = EdgeInsets.symmetric(horizontal: 20);

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(searchFiltersProvider);
    final browseAll = ref.watch(searchBrowseAllProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  const Expanded(child: SearchBox()),
                  const SizedBox(width: 10),
                  FilterButton(
                    activeCount: filters.activeCount,
                    onPressed: () => showFilterSheet(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const QuickFilterChips(padding: _gutter),
            const SizedBox(height: 8),
            Expanded(
              child: filters.isEmpty && !browseAll
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      children: [
                        CategoryGrid(
                          onSelected: ref
                              .read(searchFiltersProvider.notifier)
                              .selectCategory,
                        ),
                      ],
                    )
                  : _Results(
                      mode: ref.watch(searchViewModeProvider),
                      onModeChanged: (mode) =>
                          ref.read(searchViewModeProvider.notifier).state =
                              mode,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.mode, required this.onModeChanged});

  final SearchViewMode mode;
  final ValueChanged<SearchViewMode> onModeChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(searchResultsProvider);
    final query = ref.watch(searchFiltersProvider.select((f) => f.query));

    return results.when(
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: ErrorRetry(
          message: 'Paketler yüklenemedi.',
          onRetry: () => ref.invalidate(nearbyBagsProvider),
        ),
      ),
      data: (bags) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: ResultsHeader(
              count: bags.length,
              mode: mode,
              onModeChanged: onModeChanged,
            ),
          ),
          Expanded(
            child: bags.isEmpty
                ? SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.search_off,
                      title: 'Aramana uygun paket bulamadık',
                      actionLabel: 'Filtreleri temizle',
                      onAction: ref
                          .read(searchFiltersProvider.notifier)
                          .clearAll,
                    ),
                  )
                : switch (mode) {
                    SearchViewMode.list => SearchResultsList(
                      bags: bags,
                      query: query,
                    ),
                    SearchViewMode.map => SearchMapView(bags: bags),
                  },
          ),
        ],
      ),
    );
  }
}
