enum AuthFailureKind {
  invalidPhone,

  /// Telefon değiştirmede: numara başka bir hesapta kayıtlı.
  phoneInUse,

  /// Telefon değiştirmede: girilen numara zaten bu hesabın numarası.
  samePhone,
  wrongCode,
  expiredCode,
  tooManyRequests,
  network,
  unknown,
}

/// Giriş sırasında kullanıcıya gösterilebilecek Türkçe mesajlı hata.
class AuthFailure implements Exception {
  const AuthFailure(this.kind);

  final AuthFailureKind kind;

  String get message => switch (kind) {
    AuthFailureKind.invalidPhone => 'Geçerli bir cep telefonu numarası gir.',
    AuthFailureKind.phoneInUse =>
      'Bu numara başka bir hesapta kayıtlı. Farklı bir numara dene.',
    AuthFailureKind.samePhone => 'Bu numara zaten hesabında kayıtlı.',
    AuthFailureKind.wrongCode => 'Kod yanlış. Kontrol edip tekrar dene.',
    AuthFailureKind.expiredCode =>
      'Kod hatalı ya da süresi geçmiş. Yeni kod isteyebilirsin.',
    AuthFailureKind.tooManyRequests =>
      'Çok fazla deneme yaptın. Biraz bekleyip tekrar dene.',
    AuthFailureKind.network =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    AuthFailureKind.unknown => 'Bir sorun oluştu. Biraz sonra tekrar dene.',
  };

  @override
  String toString() => 'AuthFailure($kind)';
}
