import 'dart:async';

import '../../../core/utils/turkey_time.dart';
import '../domain/business.dart';
import '../domain/business_application.dart';
import '../domain/business_member.dart';
import 'business_repository.dart';
import 'mock_businesses.dart';

/// Backend hazır olana kadar işletmeleri, üyelikleri ve başvuruları bellekte
/// tutar. Başlangıçta [seedMockBusinesses]; mock kullanıcı (`user-1`)
/// "Moda Fırını"nın (`biz-1`) sahibidir ([seedMemberships]).
class MockBusinessRepository implements BusinessRepository {
  MockBusinessRepository({
    this.delay = const Duration(milliseconds: 300),
    this.approvalDelay = const Duration(seconds: 1),
    bool seedMemberships = true,
    DateTime Function()? clock,
  }) : _clock = clock ?? turkeyNow {
    _businesses.addAll(seedMockBusinesses(_clock()));
    if (seedMemberships) {
      _members.add(
        const BusinessMember(
          userId: 'user-1',
          businessId: 'biz-1',
          role: BusinessRole.sahip,
        ),
      );
    }
  }

  final Duration delay;

  /// Başvurunun otomatik onaylanma süresi.
  final Duration approvalDelay;
  final DateTime Function() _clock;

  final List<Business> _businesses = [];
  final List<BusinessMember> _members = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  /// Yeni paket bildirimi açık takipçi sayısı (örnek).
  static const _followers = {'biz-1': 23, 'biz-2': 41, 'biz-3': 12};

  /// İşletmenin şu anki hâli, beklemeden (mock paketler işletme bilgisini
  /// buradan alır).
  Business? currentBusiness(String id) {
    for (final business in _businesses) {
      if (business.id == id) return business;
    }
    return null;
  }

  @override
  Future<List<Business>> getBusinessesByIds(Set<String> ids) async {
    await Future<void>.delayed(delay);
    return [
      for (final id in ids)
        if (currentBusiness(id) case final b? when b.isApproved) b,
    ];
  }

  @override
  Future<Business?> getBusinessById(String id) async {
    await Future<void>.delayed(delay);
    final business = currentBusiness(id);
    return business != null && business.isApproved ? business : null;
  }

  @override
  Future<Business?> getBusiness(String id) async {
    await Future<void>.delayed(delay);
    return currentBusiness(id);
  }

  @override
  Future<MyBusiness?> getMyBusiness(String id) async {
    await Future<void>.delayed(delay);
    final business = currentBusiness(id);
    if (business == null) return null;
    // Mock tek kullanıcılı: üyelik kaydı olan ilk rol geçerli.
    for (final member in _members) {
      if (member.businessId == id) {
        return MyBusiness(business: business, role: member.role);
      }
    }
    return null;
  }

  @override
  Future<Business> apply(String userId, BusinessApplication application) async {
    await Future<void>.delayed(delay);
    final business = Business(
      id: 'biz-new-${_nextId++}',
      name: application.name,
      category: application.category,
      address: application.address,
      latitude: application.location.latitude,
      longitude: application.location.longitude,
      rating: 0,
      reviewCount: 0,
      createdAt: _clock(),
      status: BusinessStatus.beklemede,
      commissionRate: Business.defaultCommissionRate,
      ownerName: application.ownerName,
      taxNumber: application.taxNumber,
      iban: application.iban,
    );
    _businesses.add(business);
    _members.add(
      BusinessMember(
        userId: userId,
        businessId: business.id,
        role: BusinessRole.sahip,
      ),
    );
    _changes.add(null);

    // TODO(admin): Gerçekte admin panelinden onaylanır/reddedilir; komisyon
    // oranını admin belirler. Mock her başvuruyu kısa süre sonra onaylar.
    Future<void>.delayed(approvalDelay, () => _approve(business.id));
    return business;
  }

  void _approve(String businessId) {
    final business = currentBusiness(businessId);
    if (business == null || business.isApproved) return;
    final approvedAt = _clock();
    // Sunucu gibi: oran şemadaki (başvuruda yazılan) değerde kalır; yalnızca
    // durum ve ücretsiz dönem (onay + 1 ay, ay sonuna sıkıştırılır) yazılır.
    _replace(
      business.copyWith(
        status: BusinessStatus.onaylandi,
        freeUntil: addMonths(approvedAt, 1),
      ),
    );
  }

  void _replace(Business business) {
    final index = _businesses.indexWhere((b) => b.id == business.id);
    _businesses[index] = business;
    _changes.add(null);
  }

  List<MyBusiness> _myBusinesses(String userId) => [
    for (final member in _members)
      if (member.userId == userId)
        if (currentBusiness(member.businessId) case final business?)
          MyBusiness(business: business, role: member.role),
  ];

  @override
  Future<List<MyBusiness>> getMyBusinesses(String userId) async {
    await Future<void>.delayed(delay);
    return _myBusinesses(userId);
  }

  @override
  Stream<List<MyBusiness>> watchMyBusinesses(String userId) {
    StreamSubscription<void>? changes;
    late final StreamController<List<MyBusiness>> controller;
    void emit() {
      if (!controller.isClosed) controller.add(_myBusinesses(userId));
    }

    controller = StreamController<List<MyBusiness>>(
      onListen: () {
        // Önce değişikliklere abone olunur; ilk okuma beklerken gelen
        // değişiklik kaçmasın.
        changes = _changes.stream.listen((_) => emit());
        Future<void>.delayed(delay, emit);
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<int> getNotifyFollowerCount(String businessId) async {
    await Future<void>.delayed(delay);
    return _followers[businessId] ?? 0;
  }
}
