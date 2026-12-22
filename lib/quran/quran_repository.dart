import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'quran_models.dart';

/// نتيجة بحث في نص القرآن.
class QuranSearchHit {
  const QuranSearchHit({required this.ayah});

  final Ayah ayah;
}

/// مصدر نص القرآن كامل، محمّل من ملفات مدمجة في التطبيق، ويعمل بدون إنترنت.
///
/// النص المعروض والمحفوظ هو نص تنزيل حرفيًا. التطبيع العربي المستخدم في البحث
/// يُطبَّق على نسخة داخلية منفصلة تُبنى عند أول بحث، ولا يمس النص الأصلي.
class QuranRepository {
  QuranRepository({required this.ayahs, required this.meta});

  final List<Ayah> ayahs;
  final QuranMeta meta;

  List<String>? _indexWithoutAlef;
  List<String>? _indexWithAlef;

  static const String textAsset = 'assets/quran/quran-uthmani.txt';
  static const String metaAsset = 'assets/quran/quran-meta.json';

  static Future<QuranRepository> load({AssetBundle? bundle}) async {
    final AssetBundle assets = bundle ?? rootBundle;
    final String rawText = await assets.loadString(textAsset);
    final String rawMeta = await assets.loadString(metaAsset);
    return QuranRepository(
      ayahs: parseAyahs(rawText),
      meta: QuranMeta.fromJson(jsonDecode(rawMeta) as Map<String, dynamic>),
    );
  }

  /// يقرأ سطور ملف تنزيل بالشكل `سورة|آية|نص`.
  ///
  /// السطور المعلّقة (اللي تبدأ بـ `#`) هي حقوق النشر في نهاية الملف، وبتتخطى.
  static List<Ayah> parseAyahs(String raw) {
    final List<Ayah> result = <Ayah>[];
    for (final String line in const LineSplitter().convert(raw)) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final int firstBar = line.indexOf('|');
      if (firstBar <= 0) continue;
      final int secondBar = line.indexOf('|', firstBar + 1);
      if (secondBar < 0) continue;
      final int? surah = int.tryParse(line.substring(0, firstBar));
      final int? number = int.tryParse(line.substring(firstBar + 1, secondBar));
      if (surah == null || number == null) continue;
      result.add(Ayah(
        surah: surah,
        number: number,
        text: line.substring(secondBar + 1),
        index: result.length,
      ));
    }
    return result;
  }

  Ayah? ayah(int surah, int number) {
    final SurahInfo info = meta.surah(surah);
    final int index = info.firstAyahIndex + number - 1;
    if (index < 0 || index >= ayahs.length) return null;
    return ayahs[index];
  }

  List<Ayah> ayahsOfSurah(int surah) {
    final SurahInfo info = meta.surah(surah);
    return ayahs.sublist(info.firstAyahIndex, info.firstAyahIndex + info.ayahCount);
  }

  List<Ayah> ayahsOfJuz(int juz) {
    final JuzInfo info = meta.juzs[juz - 1];
    return ayahs.sublist(info.firstAyahIndex, meta.lastAyahIndexOfJuz(juz) + 1);
  }

  List<Ayah> ayahsOfPage(int page) {
    final PageInfo info = meta.pages[page - 1];
    return ayahs.sublist(info.firstAyahIndex, meta.lastAyahIndexOfPage(page) + 1);
  }

  /// يبحث عن كل كلمات الاستعلام في نص القرآن.
  ///
  /// البحث بيتم على نسخة مطبَّعة (بدون تشكيل وبتوحيد الألف والياء)، فـ«الرحمن»
  /// بتلاقي «ٱلرَّحْمَٰنِ». النص المعروض نفسه ما بيتغيّرش.
  List<QuranSearchHit> search(String query, {int limit = 200}) {
    final List<String> tokens = normalizeArabic(query)
        .split(' ')
        .where((String token) => token.isNotEmpty)
        .toList(growable: false);
    if (tokens.isEmpty) return const <QuranSearchHit>[];

    final List<String> plain = _indexWithoutAlef ??=
        ayahs.map((Ayah ayah) => normalizeArabic(ayah.text)).toList(growable: false);
    final List<String> withAlef = _indexWithAlef ??= ayahs
        .map((Ayah ayah) => normalizeArabic(ayah.text, superscriptAlefAsAlif: true))
        .toList(growable: false);

    final List<QuranSearchHit> hits = <QuranSearchHit>[];
    for (int i = 0; i < plain.length; i++) {
      final bool matches = _containsAll(plain[i], tokens) || _containsAll(withAlef[i], tokens);
      if (matches) {
        hits.add(QuranSearchHit(ayah: ayahs[i]));
        if (hits.length >= limit) break;
      }
    }
    return hits;
  }

  static bool _containsAll(String haystack, List<String> tokens) {
    for (final String token in tokens) {
      if (!haystack.contains(token)) return false;
    }
    return true;
  }

  /// تطبيع للبحث فقط: بيشيل التشكيل وعلامات الوقف، وبيوحّد الألف والياء والتاء المربوطة.
  /// [superscriptAlefAsAlif] بيحوّل الألف الخنجرية (ٰ) لألف عادية بدل ما يشيلها،
  /// عشان «العالمين» تتلاقى زي ما المستخدم بيكتبها. الفهرس بيتبني بالشكلين.
  static String normalizeArabic(String input, {bool superscriptAlefAsAlif = false}) {
    final StringBuffer buffer = StringBuffer();
    for (final int rune in input.runes) {
      // التشكيل وعلامات الضبط والوقف.
      if (rune >= 0x0610 && rune <= 0x061A) continue;
      if (rune >= 0x064B && rune <= 0x065F) continue;
      if (rune >= 0x06D6 && rune <= 0x06ED) continue;
      if (rune >= 0x08D3 && rune <= 0x08FF) continue;
      if (rune == 0x0670) {
        // الألف الخنجرية
        if (superscriptAlefAsAlif) buffer.writeCharCode(0x0627);
        continue;
      }
      if (rune == 0x0640) continue; // التطويل

      int normalized = rune;
      switch (rune) {
        case 0x0622: // آ
        case 0x0623: // أ
        case 0x0625: // إ
        case 0x0671: // ٱ
          normalized = 0x0627; // ا
          break;
        case 0x0649: // ى
        case 0x06CC: // ی
          normalized = 0x064A; // ي
          break;
        case 0x0629: // ة
          normalized = 0x0647; // ه
          break;
        case 0x06A9: // ک
          normalized = 0x0643; // ك
          break;
        case 0x06AF: // گ
          normalized = 0x0643;
          break;
        default:
          break;
      }
      buffer.writeCharCode(normalized);
    }
    return buffer
        .toString()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }
}
