/// Cihaz token'ı RPC'lerinden dönen hata (sınıf `GD`).
enum PushFailureKind { noSession, invalidParameter }

class PushException implements Exception {
  const PushException(this.kind);

  final PushFailureKind kind;

  @override
  String toString() => 'PushException($kind)';
}
