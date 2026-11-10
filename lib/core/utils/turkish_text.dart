/// Türkçe kurallarına göre büyük/küçük harf duyarsız arama.
///
/// Dart'ın `toLowerCase()`'i Türkçe değildir: "I" → "i" ve "İ" → "i̇" (iki
/// karakter) verir. Burada "I" → "ı", "İ" → "i" yapılır; böylece "ISPANAK"
/// "ıspanak"ı, "İSTANBUL" "istanbul"u bulur ama "ı" ile "i" birbirine
/// karışmaz.
abstract final class TurkishText {
  /// Türkçe küçük harfe çevirir. Uzunluk korunur (her karakter tek
  /// karaktere dönüşür); böylece eşleşme konumları orijinal metinde de
  /// geçerlidir.
  static String fold(String text) {
    final buffer = StringBuffer();
    for (final unit in text.codeUnits) {
      final char = String.fromCharCode(unit);
      switch (char) {
        case 'I':
          buffer.write('ı');
        case 'İ':
          buffer.write('i');
        default:
          final lower = char.toLowerCase();
          buffer.write(lower.length == 1 ? lower : char);
      }
    }
    return buffer.toString();
  }

  /// Türkçe büyük harfe çevirir: "i" → "İ", "ı" → "I".
  static String upper(String text) {
    final buffer = StringBuffer();
    for (final unit in text.codeUnits) {
      final char = String.fromCharCode(unit);
      buffer.write(switch (char) {
        'i' => 'İ',
        'ı' => 'I',
        _ => char.toUpperCase(),
      });
    }
    return buffer.toString();
  }

  /// Aramayı kelimelere böler (katlanmış hâlde, boşlar atılır).
  static List<String> words(String query) =>
      fold(query)
          .split(RegExp(r'\s+'))
          .where((word) => word.isNotEmpty)
          .toList();

  /// [text], [word]'ü (katlanmış) içeriyor mu.
  static bool containsWord(String text, String word) =>
      fold(text).contains(word);

  /// [text] içinde [query] kelimelerinin geçtiği aralıklar (başlangıç,
  /// bitiş), sıralı ve birleştirilmiş.
  static List<(int, int)> matches(String text, String query) {
    final folded = fold(text);
    final ranges = <(int, int)>[];
    for (final word in words(query)) {
      var from = 0;
      while (true) {
        final index = folded.indexOf(word, from);
        if (index < 0) break;
        ranges.add((index, index + word.length));
        from = index + word.length;
      }
    }
    ranges.sort((a, b) => a.$1.compareTo(b.$1));

    final merged = <(int, int)>[];
    for (final range in ranges) {
      if (merged.isNotEmpty && range.$1 <= merged.last.$2) {
        final last = merged.removeLast();
        merged.add((last.$1, range.$2 > last.$2 ? range.$2 : last.$2));
      } else {
        merged.add(range);
      }
    }
    return merged;
  }
}
