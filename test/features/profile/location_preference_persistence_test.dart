import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/location/location_providers.dart';
import 'package:gida_app/core/location/location_service.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/auth/data/auth_repository.dart';
import 'package:gida_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:gida_app/features/profile/data/location_preference_store.dart';
import 'package:gida_app/features/profile/domain/location_preference.dart';
import 'package:gida_app/features/profile/presentation/providers/location_preference_providers.dart';
import 'package:gida_app/features/profile/presentation/providers/user_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/fake_auth_repository.dart';

class _NoLocation implements LocationService {
  @override
  Future<GeoPoint?> currentLocation() async => null;
}

Future<SharedPreferences> _prefs([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

/// Uygulama (yeniden) açılıyormuş gibi taze bir kapsayıcı kurar.
ProviderContainer _boot(SharedPreferences prefs, {AuthRepository? auth}) {
  final container = ProviderContainer(
    overrides: [
      locationPreferenceStoreProvider.overrideWithValue(
        LocationPreferenceStore(prefs),
      ),
      locationServiceProvider.overrideWithValue(_NoLocation()),
      if (auth != null) authRepositoryProvider.overrideWithValue(auth),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _tick() => Future<void>.delayed(Duration.zero);

void main() {
  group('LocationPreferenceStore', () {
    test('kaydet ve oku: semt', () async {
      final store = LocationPreferenceStore(await _prefs());
      await store.save(const LocationPreference.district(District.goztepe));
      expect(store.read().district?.id, 'goztepe');
    });

    test('kaydet ve oku: mevcut konum', () async {
      final store = LocationPreferenceStore(await _prefs());
      await store.save(const LocationPreference.district(District.goztepe));
      await store.save(const LocationPreference.currentLocation());
      expect(store.read().usesCurrentLocation, isTrue);
    });

    test('kayıt yoksa varsayılan (mevcut konum)', () async {
      final store = LocationPreferenceStore(await _prefs());
      expect(store.read().usesCurrentLocation, isTrue);
    });

    test('bozuk ve bilinmeyen değerler varsayılana döner', () async {
      for (final raw in [
        '',
        'district:',
        'district:yok',
        'xyz',
        'DISTRICT:moda',
      ]) {
        final store = LocationPreferenceStore(
          await _prefs({LocationPreferenceStore.key: raw}),
        );
        expect(store.read().usesCurrentLocation, isTrue, reason: raw);
      }
    });

    test('yanlış türde değer çökmez', () async {
      final store = LocationPreferenceStore(
        await _prefs({LocationPreferenceStore.key: 42}),
      );
      expect(store.read().usesCurrentLocation, isTrue);
    });

    test('koordinat saklanmaz: yalnızca tür + kimlik', () async {
      final prefs = await _prefs();
      await LocationPreferenceStore(prefs)
          .save(const LocationPreference.district(District.fenerbahce));
      expect(prefs.getKeys(), {LocationPreferenceStore.key});
      expect(
        prefs.getString(LocationPreferenceStore.key),
        'district:fenerbahce',
      );
    });

    test('clear siler', () async {
      final prefs = await _prefs();
      final store = LocationPreferenceStore(prefs);
      await store.save(const LocationPreference.district(District.moda));
      await store.clear();
      expect(prefs.getKeys(), isEmpty);
    });
  });

  group('provider', () {
    test('seçim kaydedilir; yeniden açılışta geri gelir', () async {
      final prefs = await _prefs();
      _boot(prefs)
          .read(locationPreferenceProvider.notifier)
          .selectDistrict(District.yeldegirmeni);
      await _tick();

      final second = _boot(prefs); // uygulama yeniden kuruldu
      expect(
        second.read(locationPreferenceProvider).district?.id,
        'yeldegirmeni',
      );
      expect(second.read(locationLabelProvider), District.yeldegirmeni.label);
    });

    test('"Mevcut konumum" seçimi de kalıcıdır', () async {
      final prefs = await _prefs({
        LocationPreferenceStore.key: 'district:moda',
      });
      await _boot(prefs)
          .read(locationPreferenceProvider.notifier)
          .useCurrentLocation();

      final second = _boot(prefs);
      expect(
        second.read(locationPreferenceProvider).usesCurrentLocation,
        isTrue,
      );
    });

    test('açılışta bilinmeyen semt sessizce varsayılana döner', () async {
      final prefs = await _prefs({
        LocationPreferenceStore.key: 'district:kaldirilmis-semt',
      });
      final c = _boot(prefs);
      expect(c.read(locationPreferenceProvider).usesCurrentLocation, isTrue);
    });

    test('depo yoksa yalnızca bellekte çalışır', () {
      final c = ProviderContainer(
        overrides: [locationServiceProvider.overrideWithValue(_NoLocation())],
      );
      addTearDown(c.dispose);
      c.read(locationPreferenceProvider.notifier).selectDistrict(District.moda);
      expect(c.read(locationPreferenceProvider).district?.id, 'moda');
    });

    test('çıkış yapınca tercih silinir', () async {
      final prefs = await _prefs();
      final auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
      final c = _boot(prefs, auth: auth);
      c.read(authUserProvider); // oturum durumu izlenir
      c
          .read(locationPreferenceProvider.notifier)
          .selectDistrict(District.goztepe);
      await _tick();
      expect(prefs.getString(LocationPreferenceStore.key), 'district:goztepe');

      await auth.signOut();
      await _tick();

      expect(prefs.getString(LocationPreferenceStore.key), isNull);
      expect(c.read(locationPreferenceProvider).usesCurrentLocation, isTrue);
      expect(
        _boot(prefs).read(locationPreferenceProvider).usesCurrentLocation,
        isTrue,
      );
    });

    test('hesap silinince tercih silinir', () async {
      final prefs = await _prefs();
      final c = _boot(prefs);
      c.read(locationPreferenceProvider.notifier).selectDistrict(District.moda);
      await _tick();
      await c.read(currentUserProvider.future);
      await c.read(currentUserProvider.notifier).deleteAccount();

      expect(prefs.getString(LocationPreferenceStore.key), isNull);
      expect(c.read(locationPreferenceProvider).usesCurrentLocation, isTrue);
    });
  });
}
