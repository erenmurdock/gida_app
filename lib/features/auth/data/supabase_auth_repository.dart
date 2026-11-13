import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/auth_failure.dart';
import '../domain/signed_in_user.dart';
import 'auth_repository.dart';

/// Supabase Auth ile telefon + SMS kodu girişi.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  static SignedInUser? _toUser(User? user) =>
      user == null ? null : SignedInUser(id: user.id, phone: user.phone ?? '');

  // `currentSession` Supabase.initialize sonrası senkron okunur (kalıcı
  // oturum yüklenmiştir).
  @override
  SignedInUser? get currentUser => _toUser(_client.auth.currentSession?.user);

  @override
  Stream<SignedInUser?> get authStateChanges => _client.auth.onAuthStateChange
      .map((state) => _toUser(state.session?.user));

  @override
  Future<void> sendOtp(String e164) async {
    try {
      await _client.auth.signInWithOtp(phone: e164);
    } on Object catch (error) {
      throw mapAuthError(error);
    }
  }

  @override
  Future<void> verifyOtp(String e164, String code) async {
    try {
      await _client.auth.verifyOTP(phone: e164, token: code, type: OtpType.sms);
    } on Object catch (error) {
      throw mapAuthError(error);
    }
  }

  @override
  Future<void> requestPhoneChange(String e164) async {
    try {
      await _client.auth.updateUser(UserAttributes(phone: e164));
    } on Object catch (error) {
      throw mapAuthError(error);
    }
  }

  @override
  Future<void> verifyPhoneChange(String e164, String code) async {
    try {
      await _client.auth.verifyOTP(
        phone: e164,
        token: code,
        type: OtpType.phoneChange,
      );
    } on Object catch (error) {
      throw mapAuthError(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on Object catch (error) {
      throw mapAuthError(error);
    }
  }
}

/// Supabase/ağ istisnasını Türkçe mesajlı `AuthFailure`'a çevirir.
///
/// Supabase yanlış ve süresi geçmiş kod için aynı hatayı (`otp_expired`)
/// döndürür; ikisi tek mesajla anlatılır.
AuthFailure mapAuthError(Object error) {
  if (error is AuthFailure) return error;
  if (error is SocketException ||
      error is TimeoutException ||
      error is AuthRetryableFetchException) {
    return const AuthFailure(AuthFailureKind.network);
  }
  if (error is AuthException) {
    final code = error.code;
    if (code == 'otp_expired') {
      return const AuthFailure(AuthFailureKind.expiredCode);
    }
    if (code == 'over_sms_send_rate_limit' ||
        code == 'over_request_rate_limit' ||
        error.statusCode == '429') {
      return const AuthFailure(AuthFailureKind.tooManyRequests);
    }
    if (code == 'phone_exists') {
      return const AuthFailure(AuthFailureKind.phoneInUse);
    }
    if (code == 'validation_failed' || code == 'phone_not_found') {
      return const AuthFailure(AuthFailureKind.invalidPhone);
    }
  }
  return const AuthFailure(AuthFailureKind.unknown);
}
