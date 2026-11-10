/// Kullanıcının bildirim tercihleri. Push bildirimleri 2. aşamada; şimdilik
/// yalnızca tercih kaydedilir.
class NotificationSettings {
  const NotificationSettings({
    this.favoriteNewBag = true,
    this.pickupReminder = true,
    this.campaigns = false,
  });

  /// Favori işletmede paket çıkınca. İşletme bazında ayrıca
  /// `favorites.bildirim` ile kapatılabilir.
  final bool favoriteNewBag;

  /// Teslim saatinden 30 dk önce hatırlat.
  final bool pickupReminder;

  /// Kampanya ve duyurular (pazarlama izni; varsayılan kapalı).
  final bool campaigns;

  NotificationSettings copyWith({
    bool? favoriteNewBag,
    bool? pickupReminder,
    bool? campaigns,
  }) => NotificationSettings(
    favoriteNewBag: favoriteNewBag ?? this.favoriteNewBag,
    pickupReminder: pickupReminder ?? this.pickupReminder,
    campaigns: campaigns ?? this.campaigns,
  );

  @override
  bool operator ==(Object other) =>
      other is NotificationSettings &&
      other.favoriteNewBag == favoriteNewBag &&
      other.pickupReminder == pickupReminder &&
      other.campaigns == campaigns;

  @override
  int get hashCode => Object.hash(favoriteNewBag, pickupReminder, campaigns);
}
