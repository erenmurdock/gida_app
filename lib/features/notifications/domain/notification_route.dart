import '../../../core/router/app_router.dart';

final _routePattern = RegExp(
  r'^/(bag|order)/'
  r'([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})$',
);

/// Bildirim data'sındaki `rota` için BEYAZ LİSTE: yalnızca `/bag/<uuid>` ve
/// `/order/<uuid>`. Başka her şey (kök, dış adres, sorgu, alt yol, uuid
/// olmayan id, string olmayan değer) `null` döner ve yok sayılır. Dönen yol
/// `AppRoutes` ile üretilir, ham girdi asla doğrudan kullanılmaz.
String? safeNotificationRoute(Object? raw) {
  if (raw is! String) return null;
  final match = _routePattern.firstMatch(raw);
  if (match == null) return null;
  final id = match.group(2)!.toLowerCase();
  return match.group(1) == 'bag' ? AppRoutes.bag(id) : AppRoutes.order(id);
}

/// Bildirim data'sından güvenli rota (yoksa/geçersizse `null`).
String? routeFromData(Map<String, String>? data) =>
    safeNotificationRoute(data?['rota']);
