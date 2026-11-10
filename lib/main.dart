import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/favorites/presentation/providers/favorites_providers.dart';
import 'features/profile/presentation/providers/location_preference_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  runApp(const ProviderScope(child: GidaApp()));
}

class GidaApp extends ConsumerWidget {
  const GidaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    // Favoriler açılışta paketlerle birlikte yüklensin; kalpler boş başlamasın.
    ref.listen(favoritesProvider, (_, _) {});
    // "Mevcut konumum" seçiliyse konum izni açılışta istenir; verilmezse
    // Moda kullanılır. Semt seçiliyse izin istenmez.
    ref.listen(activeLocationProvider, (_, _) {});
    return MaterialApp.router(
      title: 'Gıda App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
