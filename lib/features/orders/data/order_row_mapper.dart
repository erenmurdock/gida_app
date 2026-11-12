import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../bag/data/bag_row_mapper.dart';
import '../../bag/domain/bag_category.dart';
import '../domain/order.dart';
import '../domain/order_exception.dart';
import '../domain/order_status.dart';

/// `order_listing` (`my_orders` RPC'si) alanları zaten açıktır; ayrı sütun
/// listesi gerekmez. Gizli sütun (`commission_rate`, `odeme_id`, `user_id`)
/// bu çıktıda yoktur.
///
/// `my_orders` yalnızca müşterinin KENDİ siparişlerini döndürür; bu yüzden
/// [customerId] oturumdaki kullanıcıdır. Müşteri adı ve komisyon oranı bu
/// yoldan gelmez (işletme paneli Aşama 7'de kendi RPC'sini kullanacak):
/// ad boş, komisyon 0 kalır ve müşteri ekranları bunları okumaz.
///
/// Durum için `durum` DEĞİL `gorunen_durum` kullanılır (bitişi geçmiş
/// `odendi` → `gelmedi`).
Order orderFromRow(Map<String, dynamic> row, {required String customerId}) {
  return Order(
    id: row['id'] as String,
    bagId: row['bag_id'] as String,
    customerId: customerId,
    customerName: '',
    businessId: row['business_id'] as String,
    businessName: row['isletme_ad'] as String,
    category: BagCategory.values.byName(row['kategori'] as String),
    address: (row['isletme_adres'] as String?) ?? '',
    latitude: rowDouble(row['lat']),
    longitude: rowDouble(row['lng']),
    pickupStart: timestamptzToTurkey(row['teslim_baslangic']),
    pickupEnd: timestamptzToTurkey(row['teslim_bitis']),
    quantity: rowInt(row['adet']),
    unitPrice: rowDouble(row['birim_fiyat']),
    totalPrice: rowDouble(row['tutar']),
    originalTotal: rowDouble(row['normal_tutar']),
    commissionRate: 0,
    status: OrderStatus.fromDb(row['gorunen_durum'] as String),
    pickupCode: (row['teslim_kodu'] as String?) ?? '',
    createdAt: timestamptzToTurkey(row['olusturma_zamani']),
    rating: row['puan'] == null ? null : rowInt(row['puan']),
    pickedUpAt: row['teslim_zamani'] == null
        ? null
        : timestamptzToTurkey(row['teslim_zamani']),
  );
}

/// Sipariş RPC'sinin hatası → istemci hata türü (CLAUDE.md "Hata kodları").
/// Eşlenmeyen kodlar (GA001 oturum yok, GA007 ödeme bilgisi, 22023 adet,
/// 42501 anon, ağ hataları) için `null` döner; çağıran hatayı olduğu gibi
/// yeniden fırlatır. Saf fonksiyon.
OrderException? orderExceptionFromPostgrest(PostgrestException e) =>
    switch (e.code) {
      'GA002' || 'GA003' => const BagNotFoundException(),
      'GA004' => const ReservationClosedException(),
      'GA005' => SoldOutException(
        remaining: _detailInt(e.details, 'kalan_adet'),
      ),
      'GA006' => LimitExceededException(
        alreadyOrdered: _detailInt(e.details, 'onceki_adet'),
      ),
      'GA008' => const OrderNotFoundException(),
      'GA009' => const OrderNotActiveException(),
      'GA010' => const CancellationClosedException(),
      _ => null,
    };

/// RPC `detail` alanı JSON metni (ya da zaten çözülmüş harita); eksik/bozuksa 0.
int _detailInt(Object? details, String key) {
  try {
    final decoded = details is String ? jsonDecode(details) : details;
    if (decoded is Map && decoded[key] is num) {
      return (decoded[key] as num).toInt();
    }
  } on FormatException {
    // Bozuk ayrıntı: 0 sayılır.
  }
  return 0;
}
