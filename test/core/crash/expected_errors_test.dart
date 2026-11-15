import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/crash/expected_errors.dart';
import 'package:gida_app/features/auth/domain/auth_failure.dart';
import 'package:gida_app/features/business/domain/bag_write_exception.dart';
import 'package:gida_app/features/favorites/data/favorites_failure.dart';
import 'package:gida_app/features/orders/domain/order_exception.dart';
import 'package:gida_app/features/orders/domain/pickup_exception.dart';
import 'package:gida_app/features/profile/domain/account_deletion_exception.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('beklenen hatalar raporlanmaz', () {
    test('iş kuralı ve oturum istisnaları', () {
      expect(isExpectedError(const AuthFailure(AuthFailureKind.network)), true);
      expect(isExpectedError(const SoldOutException(remaining: 0)), true);
      expect(isExpectedError(const PickupCodeNotFoundException()), true);
      expect(isExpectedError(const NotBusinessMemberException()), true);
      expect(isExpectedError(const FavoritesFailure('x')), true);
      expect(
        isExpectedError(
          const AccountDeletionException(AccountDeletionKind.activeOrders),
        ),
        true,
      );
    });

    test('ağ hataları', () {
      expect(isExpectedError(const SocketException('yok')), true);
      expect(isExpectedError(TimeoutException('yavaş')), true);
      expect(isExpectedError(http.ClientException('koptu')), true);
    });

    test('oturum/yetki kodları ve fonksiyon 401/409', () {
      for (final code in ['GA001', 'GB001', 'GD001', '42501']) {
        expect(
          isExpectedError(PostgrestException(message: 'm', code: code)),
          true,
        );
      }
      expect(isExpectedError(const FunctionException(status: 401)), true);
      expect(isExpectedError(const FunctionException(status: 409)), true);
    });
  });

  group('beklenmeyen hatalar raporlanır', () {
    test('programlama hataları', () {
      expect(isExpectedError(StateError('kötü')), false);
      expect(isExpectedError(ArgumentError('x')), false);
      expect(isExpectedError(const FormatException('sonuc')), false);
    });

    test('GA007, 22023 ve bilinmeyen Postgrest', () {
      for (final code in ['GA007', '22023', 'XX000', null]) {
        expect(
          isExpectedError(PostgrestException(message: 'm', code: code)),
          false,
        );
      }
      expect(isExpectedError(const FunctionException(status: 500)), false);
    });
  });
}
