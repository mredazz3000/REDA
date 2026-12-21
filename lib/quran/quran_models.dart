/// نماذج بيانات القرآن الكريم.
///
/// نص القرآن نفسه محفوظ كما هو في `assets/quran/quran-uthmani.txt` بدون أي تعديل،
/// وأرقام السور والأجزاء والصفحات مأخوذة من ملف بيانات تنزيل `quran-data.xml`.
library;

/// آية واحدة من النص العثماني.
class Ayah {
  const Ayah({
    required this.surah,
    required this.number,
    required this.text,
    required this.index,
  });

  /// رقم السورة (١ إلى ١١٤).
  final int surah;

  /// رقم الآية داخل السورة (يبدأ من ١).
  final int number;

  /// نص الآية كما هو في ملف تنزيل، بدون أي تطبيع أو تعديل.
  final String text;

  /// ترتيب الآية في المصحف كامل (٠ إلى ٦٢٣٥).
  final int index;

  String get key => '$surah:$number';

  @override
  String toString() => 'Ayah($surah:$number)';
}

/// بيانات سورة.
class SurahInfo {
  const SurahInfo({
    required this.number,
    required this.name,
    required this.transliteration,
    required this.englishName,
    required this.ayahCount,
    required this.revelationType,
    required this.firstAyahIndex,
  });

  final int number;
  final String name;
  final String transliteration;
  final String englishName;
  final int ayahCount;
  final String revelationType;
  final int firstAyahIndex;

  bool get isMeccan => revelationType == 'Meccan';

  factory SurahInfo.fromJson(Map<String, dynamic> json) => SurahInfo(
        number: json['n'] as int,
        name: json['name'] as String,
        transliteration: json['tname'] as String,
        englishName: json['ename'] as String,
        ayahCount: json['ayas'] as int,
        revelationType: json['type'] as String,
        firstAyahIndex: json['start'] as int,
      );
}

/// بداية جزء.
class JuzInfo {
  const JuzInfo({
    required this.number,
    required this.surah,
    required this.ayah,
    required this.firstAyahIndex,
  });

  final int number;
  final int surah;
  final int ayah;
  final int firstAyahIndex;
}

/// بداية صفحة من صفحات المصحف (٦٠٤ صفحات).
class PageInfo {
  const PageInfo({
    required this.number,
    required this.surah,
    required this.ayah,
    required this.firstAyahIndex,
  });

  final int number;
  final int surah;
  final int ayah;
  final int firstAyahIndex;
}

/// فهرس المصحف: السور والأجزاء والصفحات.
class QuranMeta {
  QuranMeta({
    required this.surahs,
    required this.juzs,
    required this.pages,
  });

  final List<SurahInfo> surahs;
  final List<JuzInfo> juzs;
  final List<PageInfo> pages;

  SurahInfo surah(int number) => surahs[number - 1];

  /// آخر آية في الجزء (شاملة)، محسوبة من بداية الجزء اللي بعده.
  int lastAyahIndexOfJuz(int juzNumber) {
    if (juzNumber >= juzs.length) return totalAyahs - 1;
    return juzs[juzNumber].firstAyahIndex - 1;
  }

  /// آخر آية في الصفحة (شاملة).
  int lastAyahIndexOfPage(int pageNumber) {
    if (pageNumber >= pages.length) return totalAyahs - 1;
    return pages[pageNumber].firstAyahIndex - 1;
  }

  int get totalAyahs =>
      surahs.isEmpty ? 0 : surahs.last.firstAyahIndex + surahs.last.ayahCount;

  factory QuranMeta.fromJson(Map<String, dynamic> json) {
    final List<SurahInfo> surahs = (json['surahs'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(SurahInfo.fromJson)
        .toList(growable: false);

    int startIndex(int surahNumber, int ayahNumber) =>
        surahs[surahNumber - 1].firstAyahIndex + ayahNumber - 1;

    final List<JuzInfo> juzs = (json['juz'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map((Map<String, dynamic> e) {
      final int surah = e['surah'] as int;
      final int ayah = e['ayah'] as int;
      return JuzInfo(
        number: e['n'] as int,
        surah: surah,
        ayah: ayah,
        firstAyahIndex: startIndex(surah, ayah),
      );
    }).toList(growable: false);

    final List<PageInfo> pages = (json['pages'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map((Map<String, dynamic> e) {
      final int surah = e['surah'] as int;
      final int ayah = e['ayah'] as int;
      return PageInfo(
        number: e['n'] as int,
        surah: surah,
        ayah: ayah,
        firstAyahIndex: startIndex(surah, ayah),
      );
    }).toList(growable: false);

    return QuranMeta(surahs: surahs, juzs: juzs, pages: pages);
  }
}

const List<String> _arabicDigits = <String>[
  '٠',
  '١',
  '٢',
  '٣',
  '٤',
  '٥',
  '٦',
  '٧',
  '٨',
  '٩',
];

/// يحوّل الرقم لأرقام عربية-هندية (٠١٢…).
String arabicNumber(Object value) {
  final String digits = value.toString();
  final StringBuffer buffer = StringBuffer();
  for (final int code in digits.runes) {
    if (code >= 0x30 && code <= 0x39) {
      buffer.write(_arabicDigits[code - 0x30]);
    } else {
      buffer.writeCharCode(code);
    }
  }
  return buffer.toString();
}
