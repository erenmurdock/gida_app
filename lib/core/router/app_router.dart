import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/bag/presentation/bag_detail_screen.dart';
import '../../features/business/presentation/bag_form_screen.dart';
import '../../features/business/presentation/business_application_screen.dart';
import '../../features/business/presentation/business_panel_screen.dart';
import '../../features/business/presentation/pickup_scan_screen.dart';
import '../../features/business/presentation/providers/app_mode_providers.dart';
import '../../features/discover/presentation/discover_screen.dart';
import '../../features/favorites/presentation/favorites_screen.dart';
import '../../features/orders/presentation/order_confirmation_screen.dart';
import '../../features/orders/presentation/orders_screen.dart';
import '../../features/profile/presentation/help_screen.dart';
import '../../features/profile/presentation/legal_screen.dart';
import '../../features/profile/presentation/location_screen.dart';
import '../../features/profile/presentation/notification_settings_screen.dart';
import '../../features/profile/presentation/payment_methods_screen.dart';
import '../../features/profile/presentation/personal_info_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../widgets/main_shell.dart';

abstract final class AppRoutes {
  static const discover = '/kesfet';
  static const search = '/ara';
  static const orders = '/siparislerim';
  static const favorites = '/favoriler';
  static const profile = '/profil';

  /// Paket detayı; alt barın üzerinde tam ekran açılır.
  static const bagDetail = '/bag/:id';
  static String bag(String id) => '/bag/${Uri.encodeComponent(id)}';

  /// Sipariş onayı / teslim kodu; alt barın üzerinde tam ekran açılır.
  static const orderDetail = '/order/:id';
  static String order(String id) => '/order/${Uri.encodeComponent(id)}';

  /// Profil alt sayfaları; alt barın üzerinde tam ekran açılır.
  static const profilePersonalInfo = '/profil/bilgiler';
  static const profilePayment = '/profil/odeme';
  static const profileLocation = '/profil/konum';
  static const profileNotifications = '/profil/bildirimler';
  static const profileHelp = '/profil/yardim';
  static const profileLegal = '/profil/yasal';

  /// İşletme başvurusu (müşteri modunda, alt barın üzerinde).
  static const businessApply = '/isletme-basvuru';

  /// İşletme modu dalı: müşteri alt barı yoktur. Uygulama modu
  /// (`appModeProvider`) işletmeyken yalnızca bu dal açılabilir.
  static const business = '/business';
  static const businessBagNew = '/business/paket-ac';
  static const businessBagEdit = '/business/paket-duzenle';

  /// Teslim et · QR okut (kamera + elle kod girişi).
  static const businessScan = '/business/scan';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  // Mod değişince yönlendirme yeniden değerlendirilir; router yeniden
  // oluşturulmaz (gezinme geçmişi korunur).
  final mode = ValueNotifier(ref.read(appModeProvider));
  ref
    ..listen(appModeProvider, (_, next) => mode.value = next)
    ..onDispose(mode.dispose);

  return GoRouter(
    initialLocation: AppRoutes.discover,
    refreshListenable: mode,
    redirect: (context, state) {
      final inBusiness =
          state.uri.path == AppRoutes.business ||
          state.uri.path.startsWith('${AppRoutes.business}/');
      if (mode.value.isBusiness && !inBusiness) return AppRoutes.business;
      if (!mode.value.isBusiness && inBusiness) return AppRoutes.profile;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.business,
        builder: (context, state) => const BusinessPanelScreen(),
      ),
      GoRoute(
        path: AppRoutes.businessBagNew,
        builder: (context, state) => const BagFormScreen(),
      ),
      GoRoute(
        path: AppRoutes.businessBagEdit,
        builder: (context, state) => const BagFormScreen(editing: true),
      ),
      GoRoute(
        path: AppRoutes.businessScan,
        builder: (context, state) => const PickupScanScreen(),
      ),
      // Shell dışında: kök navigator'da açılır, alt bar görünmez.
      GoRoute(
        path: AppRoutes.bagDetail,
        builder: (context, state) =>
            BagDetailScreen(bagId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.orderDetail,
        builder: (context, state) =>
            OrderConfirmationScreen(orderId: state.pathParameters['id']!),
      ),
      for (final (path, screen) in [
        (AppRoutes.profilePersonalInfo, const PersonalInfoScreen()),
        (AppRoutes.profilePayment, const PaymentMethodsScreen()),
        (AppRoutes.profileLocation, const LocationScreen()),
        (AppRoutes.profileNotifications, const NotificationSettingsScreen()),
        (AppRoutes.profileHelp, const HelpScreen()),
        (AppRoutes.profileLegal, const LegalScreen()),
        (AppRoutes.businessApply, const BusinessApplicationScreen()),
      ])
        GoRoute(path: path, builder: (context, state) => screen),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.discover,
                builder: (context, state) => const DiscoverScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.search,
                builder: (context, state) => const SearchScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.orders,
                builder: (context, state) => const OrdersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.favorites,
                builder: (context, state) => const FavoritesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
