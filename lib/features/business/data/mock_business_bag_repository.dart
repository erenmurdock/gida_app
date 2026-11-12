import '../../bag/data/mock_bag_repository.dart';
import '../../bag/domain/bag.dart';
import '../../../core/utils/turkey_time.dart';
import '../domain/bag_draft.dart';
import '../domain/bag_write_exception.dart';
import 'business_bag_repository.dart';

/// Müşteri tarafıyla AYNI [MockBagRepository]'ye yazar: işletmenin açtığı
/// paket veya eklediği adet Keşfet'te hemen görünür.
class MockBusinessBagRepository implements BusinessBagRepository {
  MockBusinessBagRepository({
    required this._bags,
    this.delay = const Duration(milliseconds: 300),
    DateTime Function()? clock,
  }) : _clock = clock ?? turkeyNow;

  final MockBagRepository _bags;
  final Duration delay;
  final DateTime Function() _clock;

  Bag? _todayBag(String businessId) {
    final bags = _bags.todayBagsOf(businessId)
      ..sort((a, b) => a.pickupStart.compareTo(b.pickupStart));
    return bags.isEmpty ? null : bags.first;
  }

  void _validate(BagDraft draft, {int soldCount = 0}) {
    final errors = validateBagDraft(draft, now: _clock(), soldCount: soldCount);
    if (!errors.isValid) throw BagDraftException(errors);
  }

  @override
  Future<Bag?> getTodayBag(String businessId) async {
    await Future<void>.delayed(delay);
    return _todayBag(businessId);
  }

  @override
  Future<Bag> publishBag(String businessId, BagDraft draft) async {
    await Future<void>.delayed(delay);
    _validate(draft);
    if (_todayBag(businessId) != null) {
      throw StateError('Bugün zaten paket açılmış.');
    }
    final bag = _bags.buildBag(
      id: _bags.newBagId(businessId),
      businessId: businessId,
      description: draft.description.trim(),
      pickupStart: draft.pickupStart,
      pickupEnd: draft.pickupEnd,
      originalPrice: draft.originalPrice!,
      price: draft.price!,
      quantity: draft.quantity,
      tags: BagTags.all.where(draft.tags.contains).toList(),
    );
    _bags.putBag(bag);
    return bag;
  }

  @override
  Future<Bag> updateBag(String bagId, BagDraft draft) async {
    await Future<void>.delayed(delay);
    final bag = _bags.currentBag(bagId);
    if (bag == null) throw StateError('Paket bulunamadı.');
    _validate(draft, soldCount: bag.soldCount);
    // Sunucu (GB011) ile aynı: satış başladıysa fiyat ve saatler kilitli;
    // adet ve açıklama değişebilir.
    if (bag.soldCount > 0 &&
        (draft.originalPrice != bag.originalPrice ||
            draft.price != bag.price ||
            draft.pickupStart != bag.pickupStart ||
            draft.pickupEnd != bag.pickupEnd)) {
      throw const BagLockedAfterSaleException();
    }
    final updated = bag.copyWith(
      description: draft.description.trim(),
      pickupStart: draft.pickupStart,
      pickupEnd: draft.pickupEnd,
      originalPrice: draft.originalPrice,
      price: draft.price,
      totalCount: draft.quantity,
      remainingCount: draft.quantity - bag.soldCount,
      tags: BagTags.all.where(draft.tags.contains).toList(),
    );
    _bags.putBag(updated);
    return updated;
  }

  @override
  Future<Bag> addQuantity(String bagId, int count) async {
    if (count < 1) throw ArgumentError.value(count, 'count', 'en az 1');
    await Future<void>.delayed(delay);
    final bag = _bags.currentBag(bagId);
    if (bag == null) throw StateError('Paket bulunamadı.');
    final updated = bag.copyWith(
      totalCount: bag.totalCount + count,
      remainingCount: bag.remainingCount + count,
    );
    _bags.putBag(updated);
    return updated;
  }

  @override
  Future<BagDraft?> copyYesterday(String businessId) async {
    await Future<void>.delayed(delay);
    final yesterday = _bags.yesterdayBags(businessId)
      ..sort((a, b) => a.pickupStart.compareTo(b.pickupStart));
    if (yesterday.isEmpty) return null;
    return BagDraft.fromBag(yesterday.first).movedTo(_clock());
  }
}
