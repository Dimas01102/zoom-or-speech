/// Satu potongan teks TTS yang dibacakan dengan satu bahasa/logat.
class TtsSegment {
  const TtsSegment({required this.text, required this.language});

  final String text;

  /// Kode locale mesin TTS: `'id-ID'` atau `'en-US'`.
  final String language;

  @override
  bool operator ==(Object other) =>
      other is TtsSegment && other.text == text && other.language == language;

  @override
  int get hashCode => Object.hash(text, language);

  @override
  String toString() => 'TtsSegment($language, "$text")';
}

/// Mendeteksi bahasa teks (Indonesia atau Inggris) dari kata-kata fungsi yang
/// sering muncul. Dipakai agar suara TTS mengikuti bahasa teks hasil scan,
/// bukan hanya pengaturan bahasa pengguna.
class LanguageDetector {
  static const _indonesian = {
    'yang',
    'dan',
    'di',
    'ke',
    'dari',
    'untuk',
    'dengan',
    'pada',
    'adalah',
    'ini',
    'itu',
    'atau',
    'tidak',
    'juga',
    'sudah',
    'akan',
    'saya',
    'kamu',
    'kami',
    'kita',
    'mereka',
    'ada',
    'bisa',
    'karena',
    'jika',
    'agar',
    'sedang',
    'sama',
    'dalam',
    'oleh',
    'sebagai',
    'dapat',
    'harus',
    'belum',
    'telah',
    'lebih',
    'sangat',
    'semua',
    'setiap',
    'apa',
    'siapa',
  };

  static const _english = {
    'the',
    'and',
    'of',
    'to',
    'in',
    'is',
    'are',
    'was',
    'were',
    'for',
    'with',
    'on',
    'that',
    'this',
    'it',
    'as',
    'at',
    'by',
    'be',
    'from',
    'or',
    'an',
    'not',
    'you',
    'we',
    'they',
    'he',
    'she',
    'have',
    'has',
    'will',
    'can',
    'your',
    'our',
    'their',
    'what',
    'which',
    'when',
    'if',
    'all',
    'any',
    'but',
    'do',
    'does',
    'how',
    'who',
    'would',
    'should',
    'could',
  };

  /// Kosakata untuk memecah teks campuran per kata/frasa. Sengaja dipisah dari
  /// stopword [detect] supaya keputusan bahasa satu teks utuh tidak berubah.
  static final Set<String> _idVocab =
      '''
saya aku kamu anda dia ia kami kita mereka nya ini itu adalah ialah merupakan ada tidak bukan
belum sudah telah akan sedang masih harus bisa dapat boleh mau ingin perlu yang dan atau tetapi
tapi namun karena sebab jika kalau bila agar supaya bahwa untuk bagi dengan tanpa oleh dari ke
di pada dalam atas bawah depan belakang samping antara tentang terhadap sebagai secara seperti
bagai juga saja sangat lebih paling cukup agak hampir semua seluruh setiap tiap beberapa banyak
sedikit satu dua tiga empat lima enam tujuh delapan sembilan sepuluh pertama kedua ketiga
terakhir lalu kemudian setelah sebelum ketika saat sambil walaupun meskipun sehingga maka jadi
jadi akan sedang telah belum pernah selalu sering kadang jarang biasanya mungkin pasti tentu
tentu saja hanya cuma lagi pula bahkan apalagi misalnya contohnya yaitu yakni hingga sampai
sejak selama sampai sekitar kurang lebih paling tidak ya tidak bukan iya ok oke halo hai
selamat pagi siang sore malam terima kasih maaf tolong permisi salam kenal sampai jumpa
makan minum pergi datang pulang tidur bangun duduk berdiri berjalan berlari membaca menulis
melihat mendengar mendengarkan berbicara berkata bilang katakan membeli menjual membawa
mengambil memberi membuat melakukan bekerja bermain belajar mengajar tahu kenal pikir rasa
suka cinta sayang benci takut marah senang bahagia sedih lapar haus lelah sakit sehat membantu
mencari menemukan mendapat membuka menutup mulai berhenti menunggu bertanya menjawab memanggil
menggunakan memakai membutuhkan menginginkan mencoba berhasil gagal mencoba memperbaiki
mengubah menyimpan menghapus mengirim menerima menampilkan melihat mendengar memilih
baca tulis lihat dengar bicara kata bilang beli jual bawa ambil beri buat laku kerja main
ajar cari temu dapat buka tutup henti tunggu tanya jawab panggil pakai guna butuh coba ubah
simpan hapus kirim terima tampil pilih jalan lari tidur bangun duduk berdiri
orang manusia laki laki perempuan anak ayah ibu bapak kakak adik keluarga teman sahabat guru
murid siswa mahasiswa sekolah kelas buku meja kursi rumah kamar dapur pintu jendela jalan kota
desa kampung negara dunia waktu hari pagi siang sore malam minggu bulan tahun jam menit detik
air nasi roti sayur buah daging ikan telur susu kopi teh gula garam makanan minuman uang harga
toko pasar kerja pekerjaan kantor pabrik mobil sepeda kereta pesawat kapal tangan kaki kepala
mata telinga hidung mulut gigi rambut badan hati suara teks kata kalimat bahasa indonesia
inggris tulisan gambar foto ponsel telepon komputer layar aplikasi pengaturan pengguna
pemindaian riwayat tutorial konten layanan riwayat hasil mode pilih batal hapus simpan ubah
tambah cari buka tutup kembali lanjut selesai mulai ulang putar henti jeda cepat lambat
besar kecil panjang pendek tinggi rendah baru lama tua muda baik buruk benar salah mudah
sulit susah penting gratis mahal murah dekat jauh ramai sepi bersih kotor cantik tampan
indah bagus hebat luar biasa biasa umum khusus utama akhir awal pertama terakhir berikut
sebelumnya kosong penuh terang gelap panas dingin hangat sejuk basah kering keras lembut
berat ringan kuat lemah muda sehat sakit hidup mati lahir tumbuh bekerja beristirahat
nasi goreng mie bakso soto rendang sate tempe tahu sayur asem sambal kerupuk
membaca menulis menghitung menggambar menyanyi menari berenang bersepeda memasak
ayah ibu kakak adik nenek kakek paman bibi sepupu tetangga
merah biru hijau kuning hitam putih ungu jingga coklat abu abu muda tua
senin selasa rabu kamis jumat sabtu minggu januari februari maret april mei juni juli agustus
september oktober november desember
kiri kanan tengah atas bawah depan belakang samping luar dalam
sini situ sana mana bagaimana mengapa kenapa kapan berapa dimana
nomor alamat nama umur jenis ukuran warna bentuk jumlah total
film data menu bus hotel bank motor radio internet main film
'''
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toSet();

  static final Set<String> _enVocab =
      '''
a an the and or but if because so that this these those it its is am are was were be been being
have has had do does did will would shall should can could may might must of to in on at by for
with from as into onto about over under between through during before after above below up down
out off again then once here there when where why how what which who whom whose all any both
each few more most other some such no nor not only own same than too very just also even still
already yet ever never always often sometimes usually rarely maybe perhaps probably certainly
i me my mine myself you your yours yourself he him his himself she her hers herself we us our
ours ourselves they them their theirs themselves
hello hi hey bye goodbye good morning afternoon evening night welcome thanks thank please sorry
yes yeah okay ok sure fine great nice good bad better best worse worst happy sad angry hungry
thirsty tired sleepy sick healthy beautiful pretty handsome ugly big small large little long
short tall high low new old young fast quick slow right wrong easy hard difficult important free
expensive cheap near far clean dirty hot cold warm cool wet dry heavy light strong weak rich
poor full empty open closed true false real fake same different special common general main
first second third last next previous final initial early late
eat drink go come home sleep wake sit stand walk run read write see look watch hear listen speak
talk say tell buy sell bring take give make do work play learn study teach know think feel like
love hate want need use get got put find found open close start stop begin finish help try ask
answer call wait live stay leave move turn keep hold let set show become seem leave mean
water food rice bread meat fish egg milk coffee tea sugar salt fruit vegetable money price shop
store market job office factory car bike bicycle train plane ship boat bus truck hand foot feet
head eye ear nose mouth tooth teeth hair body heart voice text word sentence language english
indonesian book books table chair house room kitchen door window road street city town village
country world time day week month year hour minute second morning afternoon evening night today
tomorrow yesterday man woman boy girl child children father mother dad mom brother sister family
friend friends teacher student school class university phone computer laptop screen application
app settings user admin data file folder error success loading update download upload login
logout account password email internet online offline website web page site link button menu
game games gaming player players
search save delete edit add cancel confirm submit send share print copy paste click tap swipe
scan zoom photo picture image video movie film music song sound audio camera gallery history
tutorial content service credential dashboard activity report profile notification message
version feature support contact about terms privacy policy
google docs sheets slides microsoft word excel powerpoint youtube whatsapp instagram facebook
tiktok twitter android iphone apple windows linux chrome firefox python java javascript code
program programming developer software hardware wifi bluetooth server database cloud ai
cat dog bird fish animal horse cow chicken
red blue green yellow black white purple orange pink brown gray grey
monday tuesday wednesday thursday friday saturday sunday
january february march april may june july august september october november december
one two three four five six seven eight nine ten hundred thousand million
don't doesn't didn't isn't aren't wasn't weren't can't couldn't won't wouldn't shouldn't
i'm i've i'll i'd you're you've you'll you'd he's he'd she's she'd it's we're we've we'll
we'd they're they've they'll they'd that's there's what's who's let's
'''
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toSet();

  static final RegExp _wordPattern = RegExp(r"[A-Za-z]+(?:['’][A-Za-z]+)?");
  static final RegExp _sentencePattern = RegExp(r'[^.!?\n]+[.!?]*|\n+|[.!?]+');

  /// Mengembalikan 'id-ID' atau 'en-US', atau null bila bahasa tidak dapat
  /// ditentukan dengan yakin (teks terlalu pendek atau bercampur).
  static String? detect(String text) {
    final tokens = RegExp(r"[a-zA-Z]+")
        .allMatches(text.toLowerCase())
        .map((m) => m.group(0)!);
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

  /// Memecah [text] menjadi potongan per bahasa supaya kata Inggris dibacakan
  /// dengan logat Inggris dan kata Indonesia dengan logat Indonesia, termasuk
  /// dalam satu kalimat campuran.
  ///
  /// Kata yang tidak dikenali (nama, angka, kata serapan) mengikuti bahasa
  /// kata terdekat di kalimat yang sama; bila tidak ada, mengikuti bahasa
  /// kalimatnya; bila tetap tidak jelas, memakai [defaultLanguage].
  static List<TtsSegment> segment(
    String text, {
    String defaultLanguage = 'id-ID',
  }) {
    if (text.trim().isEmpty) return const [];

    final chunks = <TtsSegment>[];
    String? previousSentenceLanguage;

    for (final sentenceMatch in _sentencePattern.allMatches(text)) {
      final sentence = sentenceMatch.group(0)!;
      if (sentence.isEmpty) continue;

      final tokens = _tokenize(sentence);
      if (tokens.isEmpty) continue;

      final sentenceLanguage = _sentenceLanguage(
        tokens,
        sentence,
        previousSentenceLanguage ?? defaultLanguage,
      );
      previousSentenceLanguage = sentenceLanguage;

      var currentLanguage = sentenceLanguage;
      final buffer = StringBuffer();
      final sentenceChunks = <TtsSegment>[];
      var seenWord = false;

      void flush() {
        if (buffer.isEmpty) return;
        final segmentText = buffer.toString();
        buffer.clear();
        if (segmentText.trim().isEmpty) return;
        sentenceChunks.add(
          TtsSegment(text: segmentText, language: currentLanguage),
        );
      }

      for (final token in tokens) {
        if (!token.isWord) {
          buffer.write(token.text);
          continue;
        }
        final wordLanguage = token.language;
        if (wordLanguage == null) {
          // Kata tak dikenal mengikuti bahasa potongan sebelumnya.
          buffer.write(token.text);
          seenWord = true;
          continue;
        }
        if (!seenWord) {
          currentLanguage = wordLanguage;
          seenWord = true;
        } else if (wordLanguage != currentLanguage) {
          flush();
          currentLanguage = wordLanguage;
        }
        buffer.write(token.text);
      }
      flush();

      for (final chunk in sentenceChunks) {
        if (chunks.isNotEmpty && chunks.last.language == chunk.language) {
          final prev = chunks.removeLast();
          chunks.add(
            TtsSegment(text: prev.text + chunk.text, language: prev.language),
          );
        } else {
          chunks.add(chunk);
        }
      }
    }

    final result = <TtsSegment>[];
    for (final chunk in chunks) {
      final trimmed = chunk.text.trim();
      if (trimmed.isEmpty) continue;
      result.add(TtsSegment(text: trimmed, language: chunk.language));
    }
    return result;
  }

  static List<_Token> _tokenize(String sentence) {
    final tokens = <_Token>[];
    var index = 0;
    for (final match in _wordPattern.allMatches(sentence)) {
      if (match.start > index) {
        tokens.add(
          _Token(text: sentence.substring(index, match.start), isWord: false),
        );
      }
      final word = match.group(0)!;
      tokens.add(_Token(text: word, isWord: true, language: _classify(word)));
      index = match.end;
    }
    if (index < sentence.length) {
      tokens.add(_Token(text: sentence.substring(index), isWord: false));
    }
    return tokens;
  }

  static String _sentenceLanguage(
    List<_Token> tokens,
    String sentence,
    String fallback,
  ) {
    var id = 0, en = 0;
    for (final token in tokens) {
      if (token.language == 'en-US') en++;
      if (token.language == 'id-ID') id++;
    }
    if (en > id) return 'en-US';
    if (id > en) return 'id-ID';
    return detect(sentence) ?? fallback;
  }

  /// Mengembalikan 'en-US', 'id-ID', atau null untuk kata ambigu/tak dikenal.
  static String? _classify(String rawWord) {
    final lower = rawWord.toLowerCase().replaceAll('’', "'");
    if (lower.contains("'")) return 'en-US';
    final word = lower.endsWith("'s")
        ? lower.substring(0, lower.length - 2)
        : lower;
    final inId = _idVocab.contains(word) || _indonesian.contains(word);
    final inEn = _enVocab.contains(word) || _english.contains(word);
    if (inEn && !inId) return 'en-US';
    if (inId && !inEn) return 'id-ID';
    if (inId && inEn) return null;
    if (_looksEnglish(word)) return 'en-US';
    return null;
  }

  static bool _looksEnglish(String word) {
    if (word.length < 5) return false;
    const suffixes = [
      'tion',
      'sion',
      'ness',
      'ment',
      'ful',
      'less',
      'ous',
      'ity',
      'able',
      'ible',
      'ive',
      'ize',
      'ise',
      'ship',
      'hood',
      'ical',
      'ward',
      'wise',
      'ly',
      'ed',
    ];
    for (final suffix in suffixes) {
      if (word.endsWith(suffix)) return true;
    }
    return false;
  }
}

class _Token {
  const _Token({required this.text, required this.isWord, this.language});

  final String text;
  final bool isWord;
  final String? language;
}
