import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/config/app_config.dart';
import 'package:gida_app/core/supabase/supabase_providers.dart';
import 'package:gida_app/features/auth/data/auth_repository.dart';
import 'package:gida_app/features/auth/domain/auth_failure.dart';
import 'package:gida_app/features/auth/domain/signed_in_user.dart';
import 'package:gida_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/profile/data/mock_user_repository.dart';
import 'package:gida_app/features/profile/domain/app_user.dart';
import 'package:gida_app/features/profile/presentation/providers/user_providers.dart';
import 'package:gida_app/main.dart';

/// Kontrol edilebilir sahte oturum kaynağı.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({SignedInUser? user}) {
    _user = user;
  }

  static const validCode = '123456';
  static const signedIn = SignedInUser(id: 'u-1', phone: '905321234567');

  final _changes = StreamController<SignedInUser?>.broadcast();
  SignedInUser? _user;

  final sentTo = <String>[];
  AuthFailure? sendFailure;
  AuthFailure? verifyFailure;
  int signOutCalls = 0;

  @override
  SignedInUser? get currentUser => _user;

  @override
  Stream<SignedInUser?> get authStateChanges => _changes.stream;

  @override
  Future<void> sendOtp(String e164) async {
    final failure = sendFailure;
    if (failure != null) throw failure;
    sentTo.add(e164);
  }

  @override
  Future<void> verifyOtp(String e164, String code) async {
    final failure = verifyFailure;
    if (failure != null) throw failure;
    if (code != validCode) throw const AuthFailure(AuthFailureKind.wrongCode);
    _emit(SignedInUser(id: 'u-1', phone: e164.substring(1)));
  }

  /// Telefon değiştirme: kod gönderilen ve doğrulanan numaralar.
  final phoneChangeSentTo = <String>[];
  final phoneChangeVerified = <String>[];
  AuthFailure? phoneChangeSendFailure;
  AuthFailure? phoneChangeVerifyFailure;

  @override
  Future<void> requestPhoneChange(String e164) async {
    final failure = phoneChangeSendFailure;
    if (failure != null) throw failure;
    phoneChangeSentTo.add(e164);
  }

  @override
  Future<void> verifyPhoneChange(String e164, String code) async {
    final failure = phoneChangeVerifyFailure;
    if (failure != null) throw failure;
    if (code != validCode) throw const AuthFailure(AuthFailureKind.expiredCode);
    phoneChangeVerified.add(e164);
    // Gerçekte `public.users.telefon`'u sunucu trigger'ı günceller.
    onPhoneChanged?.call(e164);
  }

  void Function(String e164)? onPhoneChanged;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _emit(null);
  }

  void _emit(SignedInUser? user) {
    _user = user;
    _changes.add(user);
  }
}

/// Giriş akışını Supabase modundaymış gibi çalıştırır (veri mock).
Widget authApp(FakeAuthRepository auth, {MockUserRepository? users}) =>
    ProviderScope(
      overrides: [
        dataSourceProvider.overrideWithValue(DataSource.supabase),
        authRepositoryProvider.overrideWithValue(auth),
        userRepositoryProvider.overrideWithValue(users ?? MockUserRepository()),
        mockBagRepositoryProvider.overrideWithValue(MockBagRepository()),
      ],
      child: const GidaApp(),
    );

/// Adı boş, yeni kayıtlı kullanıcı.
MockUserRepository newUserRepository() => phoneOnlyUserRepository(name: '');

/// Yalnızca telefonu olan (e-postasız) kullanıcı.
MockUserRepository phoneOnlyUserRepository({String name = 'Ece Yıldız'}) =>
    MockUserRepository(
      user: AppUser(
        id: 'u-1',
        fullName: name,
        phone: '+90 532 123 45 67',
        email: '',
        memberSince: DateTime(2026, 11, 12),
      ),
    );

/// Mock gecikmelerini ve sayfa geçişlerini bekler.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }
}
