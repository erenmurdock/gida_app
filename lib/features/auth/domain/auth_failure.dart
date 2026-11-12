enum AuthFailureKind {
  invalidPhone,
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
