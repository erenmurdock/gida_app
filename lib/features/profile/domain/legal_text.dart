/// KVKK aydınlatma metni ve kullanım koşulları için YER TUTUCU içerik.
/// Yayın öncesinde hukuki olarak hazırlanmış metinle değiştirilmelidir.
class LegalSection {
  const LegalSection(this.title, this.paragraphs);

  final String title;
  final List<String> paragraphs;
}

class LegalDocument {
  const LegalDocument(this.title, this.sections);

  final String title;
  final List<LegalSection> sections;
}

const legalDocuments = [
  LegalDocument('KVKK aydınlatma metni', [
    LegalSection('Veri sorumlusu', [
      '[Şirket unvanı, adresi ve iletişim bilgileri buraya eklenecek.]',
    ]),
    LegalSection('İşlenen kişisel veriler', [
      'Kimlik ve iletişim: ad soyad, telefon numarası, e-posta adresi.',
      'Konum: yalnızca uygulama açıkken, yakındaki paketleri ve mesafeleri '
          'göstermek için kullanılır; sunucuya kaydedilmez. İstersen konum '
          'izni vermeden bir semt seçebilirsin.',
      'İşlem: siparişler, teslim kayıtları ve verdiğin puanlar. Kart '
          'bilgilerin uygulamada tutulmaz; ödeme kuruluşu tarafından '
          'saklanır.',
    ]),
    LegalSection('İşleme amaçları ve hukuki sebepler', [
      '[Sözleşmenin kurulması ve ifası, yasal yükümlülükler, açık rıza '
          'gerektiren işlemler (ör. kampanya bildirimleri) ayrı ayrı '
          'açıklanacak.]',
    ]),
    LegalSection('Aktarım', [
      '[Ödeme kuruluşu, siparişi hazırlayan işletme ve barındırma hizmeti '
          'sağlayıcısı gibi alıcı grupları ve yurt dışı aktarım durumu '
          'açıklanacak.]',
    ]),
    LegalSection('Hakların', [
      'KVKK madde 11 kapsamındaki haklarını [başvuru kanalı] üzerinden '
          'kullanabilirsin. Hesabını Profil > Kişisel bilgiler > Hesabımı '
          'sil adımlarıyla istediğin zaman silebilirsin.',
    ]),
  ]),
  LegalDocument('Kullanım koşulları', [
    LegalSection('Hizmetin tanımı', [
      'Uygulama, işletmelerin gün sonunda satamadığı ürünleri sürpriz paket '
          'olarak indirimli sunduğu bir pazar yeridir. Paketi hazırlayan ve '
          'satan işletmedir.',
    ]),
    LegalSection('Sipariş ve ödeme', [
      'Ödeme uygulama içinde alınır. Aynı işletmenin aynı günkü '
          'paketlerinden en fazla 2 adet alınabilir. Rezervasyon, teslim '
          'bitişinden 30 dakika öncesine kadar açıktır.',
    ]),
    LegalSection('İptal ve iade', [
      'Teslim başlangıcından 2 saat öncesine kadar ücretsiz iptal edilebilir. '
          'İşletme iptal ederse ücret iade edilir. Teslim saatinde '
          'gelinmezse ücret iade edilmez.',
    ]),
    LegalSection('Alerjen ve içerik', [
      'Paket içeriği sürprizdir. Gıda alerjisi olanlar rezervasyondan önce '
          'işletmeye danışmalıdır.',
    ]),
    LegalSection('Diğer hükümler', [
      '[Sorumluluğun sınırlandırılması, uyuşmazlık çözümü, mesafeli satış '
          've ön bilgilendirme hükümleri eklenecek.]',
    ]),
  ]),
];
