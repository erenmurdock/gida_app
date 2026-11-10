/// Yardım ve sık sorulanlar. CLAUDE.md'deki iş kurallarından türetildi;
/// kurallar değişirse burası da güncellenmeli.
class FaqItem {
  const FaqItem(this.question, this.answer);

  final String question;
  final String answer;
}

const faqItems = [
  FaqItem(
    'Sürpriz paket nedir?',
    'Fırın, pastane, restoran ve marketlerin gün sonunda satamadığı ama hâlâ '
        'tüketilebilir ürünlerden hazırladığı indirimli pakettir. İçerik '
        'güne göre değişir; işletme yalnızca genel bir açıklama yazar, '
        'paketin içinden ne çıkacağı sürprizdir.',
  ),
  FaqItem(
    'Nasıl teslim alırım?',
    'Paketi uygulamada rezerve edip ödersin. Belirtilen teslim saati '
        'aralığında işletmeye git; Siparişlerim\'deki QR kodu veya 6 haneli '
        'teslim kodunu göster. İşletme kodu okuttuğunda sipariş teslim '
        'alınmış olur.',
  ),
  FaqItem(
    'Ne zamana kadar iptal edebilirim?',
    'Teslim başlangıç saatinden 2 saat öncesine kadar ücretsiz iptal '
        'edebilirsin; ödediğin tutar kartına iade edilir ve paket tekrar '
        'satışa açılır. Bu süreden sonra iptal edilemez.',
  ),
  FaqItem(
    'Gelemezsem ne olur?',
    'Teslim saati içinde gelmezsen sipariş "Teslim alınmadı" olarak '
        'kapanır ve ücret iade edilmez; çünkü işletme paketi senin için '
        'ayırmıştır. Gelemeyeceğini biliyorsan ücretsiz iptal süresi '
        'dolmadan iptal et.',
  ),
  FaqItem(
    'İşletme siparişimi iptal ederse?',
    'İşletme siparişini iptal ederse ödediğin tutarın tamamı kartına iade '
        'edilir.',
  ),
  FaqItem(
    'Alerjim var, ne yapmalıyım?',
    'Paket içeriği sürpriz olduğu için alerjen bilgisi önceden kesin '
        'olarak bilinemez. Gıda alerjin varsa rezervasyon yapmadan önce '
        'işletmeye danış.',
  ),
  FaqItem(
    'Neden en fazla 2 paket alabiliyorum?',
    'Paketlerin daha çok kişiye ulaşması için aynı işletmenin aynı günkü '
        'paketlerinden en fazla 2 adet alınabilir.',
  ),
];
