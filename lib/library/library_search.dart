/// البحث جوه الكتاب: تنضيف النص العربي ومطابقته.
///
/// البحث بيشتغل على النص اللي على الجهاز بس، فمفيش أي طلب شبكة وقت الكتابة.
library;

import 'library_models.dart';

/// حروف التشكيل والعلامات اللي بتتشال قبل المطابقة.
const List<int> _diacritics = <int>[
  0x0610, 0x0611, 0x0612, 0x0613, 0x0614, 0x0615, 0x0616, 0x0617, 0x0618,
  0x0619, 0x061A, 0x064B, 0x064C, 0x064D, 0x064E, 0x064F, 0x0650, 0x0651,
  0x0652, 0x0653, 0x0654, 0x0655, 0x0656, 0x0657, 0x0658, 0x065F, 0x0670,
  0x06D6, 0x06D7, 0x06D8, 0x06D9, 0x06DA, 0x06DB, 0x06DC, 0x06DF, 0x06E0,
  0x06E1, 0x06E2, 0x06E3, 0x06E4, 0x06E7, 0x06E8, 0x06EA, 0x06EB, 0x06EC,
  0x06ED, 0x0640,
];

/// بيحوّل نص عربي لصورة موحّدة عشان البحث يلاقي الكلمة مهما اتكتبت إزاي.
///
/// - بيشيل التشكيل والتطويل.
/// - بيوحّد الألف (أ إ آ ٱ ← ا) والياء (ى ← ي) والتاء المربوطة (ة ← ه).
/// - بيحوّل الأرقام العربية لأرقام عادية.
/// - بيشيل الترقيم والمسافات الزيادة.
String normalizeArabic(String input) {
  final StringBuffer buffer = StringBuffer();
  bool lastWasSpace = true;
  for (final int rune in input.runes) {
    if (_diacritics.contains(rune)) continue;
    int mapped = rune;
    if (rune == 0x0623 || rune == 0x0625 || rune == 0x0622 || rune == 0x0671) {
      mapped = 0x0627; // أ إ آ ٱ ← ا
    } else if (rune == 0x0649) {
      mapped = 0x064A; // ى ← ي
    } else if (rune == 0x0629) {
      mapped = 0x0647; // ة ← ه
    } else if (rune >= 0x0660 && rune <= 0x0669) {
      mapped = 0x30 + (rune - 0x0660); // ٠-٩ ← 0-9
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      mapped = 0x30 + (rune - 0x06F0); // ۰-۹ ← 0-9
    }
    final bool isSpace = mapped == 0x20 || mapped == 0x0A || mapped == 0x09;
    final bool isPunctuation = (mapped >= 0x21 && mapped <= 0x2F) ||
        (mapped >= 0x3A && mapped <= 0x40) ||
        mapped == 0x060C || // ،
        mapped == 0x061B || // ؛
        mapped == 0x061F || // ؟
        mapped == 0x06D4 || // ۔
        (mapped >= 0x066A && mapped <= 0x066D);
    if (isSpace || isPunctuation) {
      if (!lastWasSpace) buffer.writeCharCode(0x20);
      lastWasSpace = true;
      continue;
    }
    buffer.writeCharCode(mapped);
    lastWasSpace = false;
  }
  return buffer.toString().trim();
}

/// نتيجة بحث واحدة.
class SearchHit {
  const SearchHit({
    required this.volume,
    required this.chapterIndex,
    required this.chapterTitle,
    required this.snippet,
  });

  final int volume;
  final int chapterIndex;
  final String chapterTitle;

  /// المقطع اللي فيه الكلمة، عشان المستخدم يشوفها في سياقها.
  final String snippet;
}

/// بيبني فهرس بحث لكتاب كامل: فقرة فقرة، منضّفة مرة واحدة.
class BookSearchIndex {
  BookSearchIndex(this.bookId, List<BookVolume> volumes) {
    for (final BookVolume volume in volumes) {
      for (int index = 0; index < volume.chapters.length; index++) {
        final BookChapter chapter = volume.chapters[index];
        for (final String paragraph in chapter.paragraphs) {
          final String normalized = normalizeArabic(paragraph);
          if (normalized.isEmpty) continue;
          _entries.add(
            _Entry(
              volume: volume.volume,
              chapterIndex: index,
              chapterTitle: chapter.title,
              text: paragraph,
              normalized: normalized,
            ),
          );
        }
      }
    }
  }

  final String bookId;
  final List<_Entry> _entries = <_Entry>[];

  /// عدد الفقرات المفهرسة.
  int get size => _entries.length;

  /// بحث بسيط: تطابق نصي على الصورة المنضّفة.
  ///
  /// [limit] بيمنع إن نتيجة عامة جدًا ترجّع آلاف السطور.
  List<SearchHit> search(String query, {int limit = 200}) {
    final String needle = normalizeArabic(query);
    if (needle.length < 2) return const <SearchHit>[];
    final List<SearchHit> hits = <SearchHit>[];
    for (final _Entry entry in _entries) {
      final int at = entry.normalized.indexOf(needle);
      if (at < 0) continue;
      hits.add(
        SearchHit(
          volume: entry.volume,
          chapterIndex: entry.chapterIndex,
          chapterTitle: entry.chapterTitle,
          snippet: _snippet(entry.text, at, needle.length),
        ),
      );
      if (hits.length >= limit) break;
    }
    return hits;
  }

  /// بيقص حوالي الكلمة عشان النتيجة تفضل قصيرة ومفيدة.
  static String _snippet(String text, int at, int length) {
    const int before = 60;
    const int after = 110;
    // الموقع جوه النص المنضّف قريب من الموقع الأصلي، بس مش بالظبط لو فيه تشكيل،
    // فبناخد نافذة أوسع حوالين أول تطابق تقريبي.
    final int start = (at - before).clamp(0, text.length);
    final int end = (at + length + after).clamp(0, text.length);
    final String cut = text.substring(start, end).trim();
    return '${start > 0 ? '…' : ''}$cut${end < text.length ? '…' : ''}';
  }
}

class _Entry {
  const _Entry({
    required this.volume,
    required this.chapterIndex,
    required this.chapterTitle,
    required this.text,
    required this.normalized,
  });

  final int volume;
  final int chapterIndex;
  final String chapterTitle;
  final String text;
  final String normalized;
}
