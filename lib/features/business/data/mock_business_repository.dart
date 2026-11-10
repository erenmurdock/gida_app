import '../domain/business.dart';
import 'business_repository.dart';
import 'mock_businesses.dart';

/// Backend hazır olana kadar [mockBusinesses] listesinden okur.
class MockBusinessRepository implements BusinessRepository {
  MockBusinessRepository({this.delay = const Duration(milliseconds: 300)});

  final Duration delay;

  @override
  Future<Business?> getBusinessById(String id) async {
    await Future<void>.delayed(delay);
    for (final business in mockBusinesses) {
      if (business.id == id) return business;
    }
    return null;
  }
}
