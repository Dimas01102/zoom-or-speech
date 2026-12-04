/// Mendeteksi bahasa teks (Indonesia atau Inggris) dari kata-kata fungsi yang
/// sering muncul. Dipakai agar suara TTS mengikuti bahasa teks hasil scan,
/// bukan hanya pengaturan bahasa pengguna.
class LanguageDetector {
  static const _indonesian = {
    'yang', 'dan', 'di', 'ke', 'dari', 'untuk', 'dengan', 'pada', 'adalah', 'ini', 'itu',
    'atau', 'tidak', 'juga', 'sudah', 'akan', 'saya', 'kamu', 'kami', 'kita', 'mereka',
    'ada', 'bisa', 'karena', 'jika', 'agar', 'sedang', 'sama', 'dalam', 'oleh', 'sebagai',
    'dapat', 'harus', 'belum', 'telah', 'lebih', 'sangat', 'semua', 'setiap', 'apa', 'siapa',
  };

  static const _english = {
    'the', 'and', 'of', 'to', 'in', 'is', 'are', 'was', 'were', 'for', 'with', 'on', 'that',
    'this', 'it', 'as', 'at', 'by', 'be', 'from', 'or', 'an', 'not', 'you', 'we', 'they', 'he',
    'she', 'have', 'has', 'will', 'can', 'your', 'our', 'their', 'what', 'which', 'when', 'if',
    'all', 'any', 'but', 'do', 'does', 'how', 'who', 'would', 'should', 'could',
  };

  /// Mengembalikan 'id-ID' atau 'en-US', atau null bila bahasa tidak dapat
  /// ditentukan dengan yakin (teks terlalu pendek atau bercampur).
  static String? detect(String text) {
    final tokens = RegExp(r"[a-zA-Z]+").allMatches(text.toLowerCase()).map((m) => m.group(0)!);
    var id = 0, en = 0, total = 0;
    for (final t in tokens) {
      total++;
      if (_indonesian.contains(t)) id++;
      if (_english.contains(t)) en++;
    }
    if (total < 3) return null;
    if (en >= 2 && en >= id * 2) return 'en-US';
    if (id >= 2 && id >= en * 2) return 'id-ID';
    return null;
  }
}