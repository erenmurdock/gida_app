/// Android bildirim kanalı. `id`, sunucudaki `bildirim_turu` değerleri ve FCM
/// `notification.channel_id` ile BİREBİR aynıdır (bkz. CLAUDE.md, B2b).
class NotificationChannel {
  const NotificationChannel(this.id, this.name, this.description);

  final String id;
  final String name;
  final String description;
}

abstract final class NotificationChannels {
  static const bagPublished = NotificationChannel(
    'paket_cikti',
    'Paket çıktı',
    'Favori işletmen yeni paket açtığında.',
  );
  static const pickupReminder = NotificationChannel(
    'teslim_hatirlatma',
    'Teslim hatırlatması',
    'Teslim saatin yaklaştığında.',
  );

  static const all = [bagPublished, pickupReminder];

  /// Kanal bilgisi gelmeyen mesajlarda varsayılan kanal.
  static NotificationChannel byId(String? id) =>
      all.firstWhere((c) => c.id == id, orElse: () => bagPublished);
}
