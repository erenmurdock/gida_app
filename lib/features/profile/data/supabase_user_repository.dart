import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/phone_number.dart';
import '../../bag/data/bag_row_mapper.dart';
import '../domain/account_deletion_exception.dart';
import '../domain/app_user.dart';
import 'account_deletion_mapper.dart';
import 'user_repository.dart';

/// Supabase `users` tablosu. İstemci yalnızca kendi satırını okur ve yalnızca
/// `ad`'ı günceller (RLS/GRANT); telefon ve e-posta salt okunurdur.
class SupabaseUserRepository implements UserRepository {
  SupabaseUserRepository(this._client);

  final SupabaseClient _client;

  // Gizli sütun yok ama `select *` kuralına uymamak için sütunlar açık yazılır.
  static const _columns = 'id, ad, telefon, email, olusturma_zamani';

  @override
  Future<AppUser?> getCurrentUser() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;
    final row = await _client
        .from('users')
        .select(_columns)
        .eq('id', authUser.id)
        .maybeSingle();
    if (row == null) return null;
    return _fromRow(row);
  }

  /// Yalnızca [fullName] yazılır; [phone] ve [email] yok sayılır (değiştirme
  /// sonraki aşamada).
  @override
  Future<AppUser> updateProfile({
    required String fullName,
    required String phone,
    required String email,
  }) async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) throw StateError('Oturum açık değil.');
    final row = await _client
        .from('users')
        .update({'ad': fullName})
        .eq('id', authUser.id)
        .select(_columns)
        .single();
    return _fromRow(row);
  }

  /// `delete-account` Edge Function'ını çağırır (oturum token'ı istemciden
  /// otomatik gider). Reddedilirse [AccountDeletionException]; başarıda yerel
  /// oturum kapatılır (sunucu kullanıcıyı sildiği için ağa çıkılmaz).
  @override
  Future<void> deleteAccount() async {
    try {
      await _client.functions.invoke('delete-account');
    } on FunctionException catch (error) {
      throw accountDeletionExceptionFromFunction(error);
    } on Object {
      throw const AccountDeletionException(AccountDeletionKind.failed);
    }
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } on Object {
      // Hesap silindi; yerel temizlik hatası kullanıcıya hata olarak gösterilmez.
    }
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  static AppUser _fromRow(Map<String, dynamic> row) => AppUser(
    id: row['id'] as String,
    fullName: (row['ad'] as String?) ?? '',
    phone: PhoneNumber.display((row['telefon'] as String?) ?? ''),
    email: (row['email'] as String?) ?? '',
    memberSince: timestamptzToTurkey(row['olusturma_zamani']),
  );
}
