import 'package:supabase_flutter/supabase_flutter.dart';

import '../../business/data/business_error_mapper.dart';
import '../domain/order.dart';
import '../domain/order_exception.dart';
import '../domain/pickup_exception.dart';
import '../domain/pickup_qr.dart';
import 'order_repository.dart';
import 'order_row_mapper.dart';
import 'pickup_result_mapper.dart';

/// Sipariş akışı: müşteri tarafı `create_order`, `cancel_order`, `my_orders`
/// RPC'leri ve `reviews` insert'i (hata kodları [orderExceptionFromPostgrest]
/// ile istemci hatalarına çevrilir); işletme tarafı `verify_pickup`
/// ([verifyPickup]).
class SupabaseOrderRepository implements OrderRepository {
  SupabaseOrderRepository(this._client, {String? Function()? currentUserId})
    : _currentUserId = currentUserId ?? (() => _client.auth.currentUser?.id);

  final SupabaseClient _client;
  final String? Function() _currentUserId;

  /// Postgres `invalid_text_representation`: id uuid değil (mock'tan kalan
  /// `order-1` gibi); "bulunamadı" sayılır.
  static const _invalidUuid = '22P02';
  static const _duplicateKey = '23505';
  static const _insufficientPrivilege = '42501';
  static const _checkViolation = '23514';

  String get _userId => _currentUserId() ?? '';

  @override
  Future<Order> createOrder(
    String bagId,
    int quantity, {
    String? paymentId,
  }) async {
    final String orderId;
    try {
      orderId = await _client.rpc<dynamic>(
        'create_order',
        params: {
          'p_bag_id': bagId,
          'p_adet': quantity,
          'p_odeme_yontemi': 'online',
          'p_odeme_id': paymentId,
        },
      ) as String;
    } on PostgrestException catch (e) {
      throw _mapped(e, invalidId: const BagNotFoundException());
    }
    final order = await getOrderById(orderId);
    // Sipariş az önce oluştu; okunamıyorsa beklenmedik bir durumdur.
    return order ?? (throw const OrderNotFoundException());
  }

  @override
  Future<Order?> getOrderById(String id) async {
    try {
      final rows = await _myOrders({'p_order_id': id});
      return rows.isEmpty ? null : rows.first;
    } on PostgrestException catch (e) {
      if (e.code == _invalidUuid) return null;
      rethrow;
    }
  }

  @override
  Future<List<Order>> getActiveOrders() => _myOrders({'p_aktif': true});

  @override
  Future<List<Order>> getPastOrders() => _myOrders({'p_aktif': false});

  @override
  Future<Order> cancelOrder(String orderId) async {
    try {
      await _client.rpc<dynamic>(
        'cancel_order',
        params: {'p_order_id': orderId},
      );
    } on PostgrestException catch (e) {
      throw _mapped(e, invalidId: const OrderNotFoundException());
    }
    final order = await getOrderById(orderId);
    return order ?? (throw const OrderNotFoundException());
  }

  @override
  Future<Order> rateOrder(String orderId, int rating) async {
    if (rating < Order.minRating || rating > Order.maxRating) {
      throw ArgumentError.value(rating, 'rating', 'Puan 1-5 arasında olmalı.');
    }
    try {
      await _client.from('reviews').insert({
        'order_id': orderId,
        'puan': rating,
      });
    } on PostgrestException catch (e) {
      switch (e.code) {
        case _duplicateKey:
          throw const AlreadyRatedException();
        // RLS: teslim edilmemiş ya da başkasının siparişi.
        case _insufficientPrivilege:
          throw const OrderNotRateableException();
        case _invalidUuid:
          throw const OrderNotFoundException();
        case _checkViolation:
          throw ArgumentError.value(
            rating,
            'rating',
            'Puan 1-5 arasında olmalı.',
          );
        default:
          rethrow;
      }
    }
    final order = await getOrderById(orderId);
    return order ?? (throw const OrderNotFoundException());
  }

  /// `verify_pickup`. QR → `p_order_id` + `p_kod` (içerik [PickupQr.parse] ile
  /// çözülür); elle giriş → yalnızca `p_kod`. Biçimi bozuk QR/kod ağa
  /// çıkmaz ([PickupCodeNotFoundException]; sunucu da bunu deneme saymaz).
  /// Sunucu reddi `sonuc` alanındadır ([orderFromPickupResult]); yalnızca
  /// oturum/üyelik hatası (GB001/GB002) raise edilir, GB002/42501
  /// [NotBusinessMemberException] olur. QR'daki id uuid değilse (22P02)
  /// [PickupCodeNotFoundException].
  @override
  Future<Order> verifyPickup(
    String businessId,
    PickupInput input, {
    bool allowEarly = false,
  }) async {
    final String? orderId;
    final String code;
    switch (input) {
      case QrPickupInput(:final payload):
        final parsed = PickupQr.parse(payload);
        if (parsed == null) throw const PickupCodeNotFoundException();
        orderId = parsed.orderId;
        code = parsed.pickupCode;
      case CodePickupInput(code: final entered):
        final trimmed = entered.trim();
        if (!PickupQr.isPickupCode(trimmed)) {
          throw const PickupCodeNotFoundException();
        }
        orderId = null;
        code = trimmed;
    }

    final Object? row;
    try {
      row = await _client.rpc<dynamic>(
        'verify_pickup',
        params: {
          'p_business_id': businessId,
          'p_kod': code,
          'p_order_id': ?orderId,
          'p_erken_izin': allowEarly,
        },
      );
    } on PostgrestException catch (e) {
      if (e.code == _invalidUuid) throw const PickupCodeNotFoundException();
      throw bagWriteExceptionFromPostgrest(e) ?? e;
    }
    return orderFromPickupResult(
      Map<String, dynamic>.from(row! as Map),
      businessId: businessId,
    );
  }

  Future<List<Order>> _myOrders(Map<String, dynamic> params) async {
    final rows = await _client.rpc<List<dynamic>>('my_orders', params: params);
    final userId = _userId;
    return [
      for (final row in rows)
        orderFromRow(Map<String, dynamic>.from(row as Map), customerId: userId),
    ];
  }

  /// Bilinen hata → [OrderException]; geçersiz uuid → [invalidId]; gerisi
  /// olduğu gibi (Postgrest hatası) yeniden fırlatılır.
  Object _mapped(PostgrestException e, {required OrderException invalidId}) {
    if (e.code == _invalidUuid) return invalidId;
    return orderExceptionFromPostgrest(e) ?? e;
  }
}
