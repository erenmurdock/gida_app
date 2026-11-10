import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/bag/presentation/bag_detail_screen.dart';
import '../../features/business/presentation/business_mode_screen.dart';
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

  /// İşletme modu (şimdilik "yakında" sayfası).
  static const businessMode = '/isletme';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.discover,
    routes: [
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
        (AppRoutes.businessMode, const BusinessModeScreen()),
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
