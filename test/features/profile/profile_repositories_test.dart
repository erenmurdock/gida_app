import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/location/location_providers.dart';
import 'package:gida_app/core/location/location_service.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/profile/data/mock_notification_settings_repository.dart';
import 'package:gida_app/features/profile/data/mock_user_repository.dart';
import 'package:gida_app/features/profile/domain/location_preference.dart';
import 'package:gida_app/features/profile/domain/notification_settings.dart';
import 'package:gida_app/features/profile/presentation/providers/location_preference_providers.dart';
import 'package:gida_app/features/profile/presentation/providers/user_providers.dart';

class _FakeLocation implements LocationService {
  _FakeLocation(this.location);

  final GeoPoint? location;
  int calls = 0;

  @override
  Future<GeoPoint?> currentLocation() async {
    calls++;
    return location;
  }
}

void main() {
  group('MockUserRepository', () {
    late MockUserRepository repository;

    setUp(() => repository = MockUserRepository(delay: Duration.zero));

    test('başlangıçta demo kullanıcı', () async {
      final user = await repository.getCurrentUser();
      expect(user?.fullName, 'Deniz Kaya');
      expect(user?.memberSince, DateTime(2026, 10, 3));
    });

    test(
      'updateProfile bilgileri değiştirir, kimlik ve tarih korunur',
      () async {
        final updated = await repository.updateProfile(
          fullName: 'Deniz Yılmaz',
          phone: '+90 555 000 11 22',
          email: 'deniz@yeni.com',
        );
        expect(updated.fullName, 'Deniz Yılmaz');
        expect(updated.id, 'user-1');
        expect(updated.memberSince, DateTime(2026, 10, 3));
        expect((await repository.getCurrentUser())?.email, 'deniz@yeni.com');
      },
    );

    test('deleteAccount oturumu kapatır; sonra güncelleme yapılamaz', () async {
      await repository.deleteAccount();
      expect(await repository.getCurrentUser(), isNull);
      expect(
        () => repository.updateProfile(fullName: 'a', phone: 'b', email: 'c'),
        throwsStateError,
      );
    });

    test('signOut oturumu kapatır', () async {
      await repository.signOut();
      expect(await repository.getCurrentUser(), isNull);
    });

    test('currentUserProvider hesap silinince null olur', () async {
      final container = ProviderContainer(
        overrides: [userRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      expect((await container.read(currentUserProvider.future))?.id, 'user-1');
      await container.read(currentUserProvider.notifier).deleteAccount();
      expect(container.read(currentUserProvider).value, isNull);
    });
  });

  group('MockNotificationSettingsRepository', () {
    test('varsayılanlar: favori ve hatırlatma açık, kampanya kapalı', () async {
      final repository = MockNotificationSettingsRepository(
        delay: Duration.zero,
      );
      final settings = await repository.getSettings();
      expect(settings.favoriteNewBag, isTrue);
      expect(settings.pickupReminder, isTrue);
      expect(settings.campaigns, isFalse);
    });

    test('kaydedilen tercih okunur', () async {
      final repository = MockNotificationSettingsRepository(
        delay: Duration.zero,
      );
      const changed = NotificationSettings(campaigns: true);
      await repository.saveSettings(changed);
      expect(await repository.getSettings(), changed);
    });
  });

  group('konum tercihi', () {
    ProviderContainer container(_FakeLocation service) {
      final container = ProviderContainer(
        overrides: [locationServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      return container;
    }

    const point = GeoPoint(40.9810, 29.0250);

    test('varsayılan: mevcut konum; alınamazsa Moda', () async {
      final c = container(_FakeLocation(null));
      expect(c.read(locationPreferenceProvider).usesCurrentLocation, isTrue);
      expect(c.read(activeLocationProvider), GeoPoint.moda);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(locationLabelProvider), 'Moda, Kadıköy');
    });

    test('cihaz konumu gelince o kullanılır', () async {
      final c = container(_FakeLocation(point));
      c.listen(activeLocationProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);
      expect(c.read(activeLocationProvider), point);
      expect(c.read(locationLabelProvider), currentLocationLabel);
    });

    test('semt seçilince mesafeler o semte göre; konum izni istenmez', () {
      final service = _FakeLocation(point);
      final c = container(service);
      c
          .read(locationPreferenceProvider.notifier)
          .selectDistrict(District.goztepe);

      expect(c.read(activeLocationProvider), District.goztepe.location);
      expect(c.read(locationLabelProvider), 'Göztepe, Kadıköy');
      expect(
        c.read(distanceKmProvider(GeoPoint.moda)),
        District.goztepe.location.distanceKmTo(GeoPoint.moda),
      );
      expect(service.calls, 0);
    });

    test('"Mevcut konumumu kullan" semtten cihaz konumuna döner', () async {
      final c = container(_FakeLocation(point));
      final notifier = c.read(locationPreferenceProvider.notifier)
        ..selectDistrict(District.fenerbahce);
      await notifier.useCurrentLocation();
      expect(c.read(activeLocationProvider), point);
    });
  });
}
