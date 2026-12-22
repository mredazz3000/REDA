/// توقيت التلاوة: متى تُسمع كل آية ومتى تُسمع كل كلمة.
///
/// المصدر هو mp3quran.net (https://api.mp3quran.net/v4). التوقيتات بالملي ثانية
/// من أول الملف الصوتي للسورة.
///
/// قاعدتان أساسيتان هنا:
/// 1. مفيش أي توقيت مُصنَّع. لو المصدر مرجّعش توقيت، [SurahTimings] بتفضل فاضية
///    والشاشة بتقول «بدون تتبع آية» بدل ما تلفّق حركة.
/// 2. توقيت الكلمات بيتطابق مع نص التطبيق عن طريق محاذاة الكلمات نفسها
///    ([TimingAlignment])، مش عن طريق افتراض إن ترتيب الكلمات واحد. لو المحاذاة
///    فشلت لآية، الآية دي بترجع لتتبّع الآية كاملة.
library;

import 'quran_repository.dart' show QuranRepository;

/// مستوى التوقيت المتاح لسورة في تلاوة معيّنة.
enum TimingLevel {
  /// توقيت الآيات: بداية ونهاية كل آية.
  ayah,

  /// توقيت الكلمات: بداية ونهاية كل كلمة.
  word,
}

/// آية واحدة بتوقيتها: [ayah] رقم الآية في السورة (١ إلى آخر السورة).
///
/// القيمة ٠ عند المصدر تعني البسملة، و-١ تعني الاستعاذة؛ بنحوّلها في
/// [SurahTimings.fromAyahJson] لمفتاحين منفصلين ([basmalahAyah] و[istiadhahAyah])
/// عشان منخلطهمش بأرقام الآيات.
class AyahTiming {
  const AyahTiming({
    required this.ayah,
    required this.startMs,
    required this.endMs,
  });

  final int ayah;
  final int startMs;
  final int endMs;

  int get durationMs => endMs - startMs;

  bool contains(int ms) => ms >= startMs && ms < endMs;

  @override
  String toString() => 'AyahTiming($ayah, $startMs..$endMs)';
}

/// كلمة واحدة بتوقيتها داخل آية.
///
/// [occurrence] بيتكرر لما القارئ يعيد الكلمة: أول مرة ١، تاني مرة ٢.
class WordTiming {
  const WordTiming({
    required this.ayah,
    required this.word,
    required this.startMs,
    required this.endMs,
    this.occurrence = 1,
  });

  final int ayah;

  /// ترتيب الكلمة داخل الآية، يبدأ من ١، وبنفس ترتيب نص المصدر.
  final int word;

  final int startMs;
  final int endMs;
  final int occurrence;

  bool contains(int ms) => ms >= startMs && ms < endMs;

  @override
  String toString() => 'WordTiming($ayah:$word#$occurrence, $startMs..$endMs)';
}

/// محاذاة كلمات التوقيت مع كلمات نص التطبيق.
///
/// التوقيت جاي من المصدر بكلمات مرقّمة، ونص التطبيق جاي من تنزيل ومقسّم بطريقته
/// (بيحسب البسملة في أول آية، وعلامات الوقف ممكن تبقى كلمة لوحدها). فبنحاذي
/// النصين كلمة بكلمة بعد التطبيع، وبنطلع لكل كلمة توقيت مدى الكلمات المقابلة
/// لها في نص التطبيق.
class TimingAlignment {
  TimingAlignment._(this._ranges, this.matched, this.total);

  /// لكل ترتيب كلمة في التوقيت: مدى في نص التطبيق، أو null لو مش لاقيها.
  final Map<int, ({int start, int endExclusive})> _ranges;

  /// عدد الكلمات اللي اتطابقت.
  final int matched;

  /// عدد كلمات التوقيت كلها.
  final int total;

  /// نسبة التطابق من ٠ لـ ١.
  double get ratio => total == 0 ? 0 : matched / total;

  /// محاذاة مقبولة: بنشترط إن أغلب كلمات التوقيت اتطابقت، عشان التظليل ميبقاش
  /// على كلمة غلط.
  static const double minimumRatio = 0.8;

  bool get isUsable => total > 0 && ratio >= minimumRatio;

  /// أكبر عدد كلمات بنتخطاه في البحث عن التطابق التالي.
  static const int _lookahead = 8;

  /// أول فهرس من [from] فيه [target] جوّه [window] كلمة، أو -1.
  static int _findAhead(List<String> words, String target, int from, int window) {
    if (target.isEmpty) return -1;
    final int end = from + window < words.length ? from + window : words.length;
    for (int i = from; i < end; i++) {
      if (words[i] == target) return i;
    }
    return -1;
  }

  /// مدى كلمات التطبيق لكلمة توقيت رقم [word]، أو null.
  ({int start, int endExclusive})? rangeOf(int word) => _ranges[word];

  /// بيبني محاذاة بين كلمات التوقيت وكلمات نص التطبيق.
  ///
  /// الخوارزمية مسح واحد للأمام: لو الكلمتين متطابقتين بعد التطبيع، بنربطهم.
  /// لو لأ، بنجرّب نتخطى كلمة في النص (علامة وقف أو جزء من البسملة) أو كلمة في
  /// التوقيت (كلمة مش موجودة في نص التطبيق)، وأخيرًا بنتخطى الاتنين.
  static TimingAlignment align({
    required List<String> appWords,
    required List<String> timingWords,
  }) {
    final Map<int, ({int start, int endExclusive})> ranges =
        <int, ({int start, int endExclusive})>{};
    int matched = 0;

    final List<String> app = appWords
        .map((String word) => QuranRepository.normalizeArabic(word))
        .toList(growable: false);
    final List<String> timing = timingWords
        .map((String word) => QuranRepository.normalizeArabic(word))
        .toList(growable: false);

    int i = 0;
    int j = 0;
    while (i < app.length && j < timing.length) {
      if (app[i].isNotEmpty && app[i] == timing[j]) {
        // ترتيب الكلمة في التوقيت يبدأ من ١.
        ranges[j + 1] = (start: i, endExclusive: i + 1);
        matched++;
        i++;
        j++;
        continue;
      }

      // مش متطابقين: بندوّر على أقرب تطابق جوّه نافذة قصيرة. ده اللي بيتعامل
      // مع البسملة في أول الآية عند تنزيل، ومع علامات الوقف اللي بتتحسب كلمة.
      final int appAhead = _findAhead(app, timing[j], i + 1, _lookahead);
      final int timingAhead = _findAhead(timing, app[i], j + 1, _lookahead);
      if (appAhead >= 0 && (timingAhead < 0 || appAhead - i <= timingAhead - j)) {
        i = appAhead;
        continue;
      }
      if (timingAhead >= 0) {
        j = timingAhead;
        continue;
      }
      i++;
      j++;
    }

    return TimingAlignment._(ranges, matched, timing.length);
  }
}

/// توقيتات سورة كاملة في تلاوة واحدة.
class SurahTimings {
  const SurahTimings({
    required this.surah,
    required this.reciterCode,
    required this.level,
    required this.ayahs,
    this.words = const <WordTiming>[],
    this.complete = true,
    this.estimated = const <int>[],
    this.wordTexts = const <int, List<String>>{},
  });

  /// توقيتات فاضية: بتستخدم لما التلاوة مفيهاش توقيت للسورة.
  factory SurahTimings.none(int surah, String reciterCode) => SurahTimings(
        surah: surah,
        reciterCode: reciterCode,
        level: TimingLevel.ayah,
        ayahs: const <AyahTiming>[],
        complete: false,
      );

  final int surah;
  final String reciterCode;
  final TimingLevel level;
  final List<AyahTiming> ayahs;
  final List<WordTiming> words;

  /// هل المصدر قال إن توقيت السورة كامل.
  final bool complete;

  /// أرقام الآيات اللي المصدر حسب توقيتها بنفسه لأن الصوت مفادهاش.
  final List<int> estimated;

  /// نص كلمات المصدر لكل آية، بنفس ترتيب [words]. بيُستخدم لمحاذاة التوقيت مع
  /// نص التطبيق، وبيجي من `include=text` في نفس طلب توقيت الكلمات.
  final Map<int, List<String>> wordTexts;

  bool get hasAyahTimings => ayahs.isNotEmpty;

  bool get hasWordTimings => words.isNotEmpty;

  /// مفتاح البسملة عند المصدر (آية ٠).
  static const int basmalahAyah = 0;

  /// مفتاح الاستعاذة عند المصدر (آية -١).
  static const int istiadhahAyah = -1;

  /// الآية اللي بتتسمع في اللحظة [ms]، أو null لو الوقت بره التوقيت.
  ///
  /// بحث ثنائي على بدايات الآيات. التوقيتات مرتبة بالزمن من المصدر، بس بنرتبها
  /// هنا احتياطًا.
  AyahTiming? ayahAt(int ms) {
    if (ayahs.isEmpty) return null;
    final int index = _lastStartedBefore(ayahs.length, (int i) => ayahs[i].startMs, ms);
    if (index < 0) return null;
    final AyahTiming candidate = ayahs[index];
    return candidate.contains(ms) ? candidate : null;
  }

  /// كل الكلمات اللي بتتسمع في اللحظة [ms]. ممكن يكون أكتر من كلمة واحدة
  /// (إدغام: الكلمة التانية بتبدأ والأولى لسه متشمّلة).
  List<WordTiming> wordsAt(int ms) {
    if (words.isEmpty) return const <WordTiming>[];
    final int index = _lastStartedBefore(words.length, (int i) => words[i].startMs, ms);
    if (index < 0) return const <WordTiming>[];

    final List<WordTiming> sounding = <WordTiming>[];
    // بنرجع لورا بمقدار محدود: أطول كلمة في التلاوة مش بتتعدّى ثانيتين تقريبًا،
    // والمسح المحدود ده بيمنع أي لفة على السورة كلها.
    for (int i = index; i >= 0 && i > index - 12; i--) {
      final WordTiming word = words[i];
      if (word.contains(ms)) sounding.add(word);
    }
    sounding.sort((WordTiming a, WordTiming b) => a.startMs.compareTo(b.startMs));
    return sounding;
  }

  /// زي [ayahAt] لكن لو الوقت عدّى آخر آية (ذيل الصوت بعد نهاية التلاوة)
  /// بترجّع آخر آية، عشان التظليل ميطفيش والقارئ لسه بيخلّص.
  AyahTiming? ayahAtOrLast(int ms) {
    final AyahTiming? current = ayahAt(ms);
    if (current != null) return current;
    if (ayahs.isEmpty) return null;
    final AyahTiming last = ayahs.last;
    if (ms >= last.startMs) return last;
    return null;
  }

  /// رقم الآية اللي بتبدأ عند اللحظة [ms] أو قبلها، من غير شرط النهاية.
  /// بيتستخدم للتمرير والتقديم.
  AyahTiming? ayahNearest(int ms) {
    if (ayahs.isEmpty) return null;
    final int index = _lastStartedBefore(ayahs.length, (int i) => ayahs[i].startMs, ms);
    return index < 0 ? null : ayahs[index];
  }

  /// آخر فهرس يكون فيه [startOf] أصغر من أو يساوي [ms].
  static int _lastStartedBefore(
    int length,
    int Function(int) startOf,
    int ms,
  ) {
    int low = 0;
    int high = length - 1;
    int found = -1;
    while (low <= high) {
      final int mid = (low + high) ~/ 2;
      if (startOf(mid) <= ms) {
        found = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return found;
  }

  /// يقرأ رد المصدر `{"data": {"ayahs": [[ayah, start, end], ...]}}`.
  static SurahTimings fromAyahJson(
    Map<String, dynamic> json, {
    required int surah,
    required String reciterCode,
  }) {
    final Map<String, dynamic> data =
        (json['data'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final List<dynamic> raw =
        (data['ayahs'] as List<dynamic>?) ?? const <dynamic>[];
    final List<AyahTiming> ayahs = <AyahTiming>[];
    for (final dynamic entry in raw) {
      if (entry is! List || entry.length < 3) continue;
      final int? ayah = _asInt(entry[0]);
      final int? start = _asInt(entry[1]);
      final int? end = _asInt(entry[2]);
      if (ayah == null || start == null || end == null) continue;
      ayahs.add(AyahTiming(ayah: ayah, startMs: start, endMs: end));
    }
    ayahs.sort((AyahTiming a, AyahTiming b) => a.startMs.compareTo(b.startMs));
    return SurahTimings(
      surah: surah,
      reciterCode: reciterCode,
      level: TimingLevel.ayah,
      ayahs: ayahs,
      complete: data['complete'] as bool? ?? true,
    );
  }

  /// يقرأ رد المصدر `{"data": {"words": [[ayah, word, start, end, occurrence], ...]}}`.
  static SurahTimings fromWordJson(
    Map<String, dynamic> json, {
    required int surah,
    required String reciterCode,
    List<AyahTiming> ayahTimings = const <AyahTiming>[],
  }) {
    final Map<String, dynamic> data =
        (json['data'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final List<dynamic> raw =
        (data['words'] as List<dynamic>?) ?? const <dynamic>[];
    final List<WordTiming> words = <WordTiming>[];
    for (final dynamic entry in raw) {
      if (entry is! List || entry.length < 4) continue;
      final int? ayah = _asInt(entry[0]);
      final int? word = _asInt(entry[1]);
      final int? start = _asInt(entry[2]);
      final int? end = _asInt(entry[3]);
      if (ayah == null || word == null || start == null || end == null) continue;
      words.add(WordTiming(
        ayah: ayah,
        word: word,
        startMs: start,
        endMs: end,
        occurrence: entry.length > 4 ? (_asInt(entry[4]) ?? 1) : 1,
      ));
    }
    words.sort((WordTiming a, WordTiming b) {
      final int byStart = a.startMs.compareTo(b.startMs);
      return byStart != 0 ? byStart : a.occurrence.compareTo(b.occurrence);
    });
    final List<dynamic> estimatedRaw =
        (data['estimated'] as List<dynamic>?) ?? const <dynamic>[];
    return SurahTimings(
      surah: surah,
      reciterCode: reciterCode,
      level: words.isEmpty ? TimingLevel.ayah : TimingLevel.word,
      ayahs: ayahTimings,
      words: words,
      complete: data['complete'] as bool? ?? true,
      estimated: estimatedRaw.map(_asInt).whereType<int>().toList(growable: false),
      wordTexts: parseWordTexts(data['text']),
    );
  }

  /// يقرأ قسم `text` من رد المصدر:
  /// `{"ayahs": [[ayah, [[word_position, rasm_uthmani, rasm_imlai, word_id], ...]], ...]}`.
  static Map<int, List<String>> parseWordTexts(Object? text) {
    if (text is! Map<String, dynamic>) return const <int, List<String>>{};
    final List<dynamic> ayahs = (text['ayahs'] as List<dynamic>?) ?? const <dynamic>[];
    final Map<int, List<String>> result = <int, List<String>>{};
    for (final dynamic ayah in ayahs) {
      if (ayah is! List || ayah.length < 2) continue;
      final int? number = _asInt(ayah[0]);
      final Object? rawWords = ayah[1];
      if (number == null || rawWords is! List) continue;
      final List<String> words = <String>[];
      for (final dynamic raw in rawWords) {
        if (raw is! List || raw.length < 2) continue;
        final String? rasm = raw[1] as String?;
        if (rasm == null) continue;
        words.add(rasm);
      }
      if (words.isNotEmpty) result[number] = words;
    }
    return result;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}

/// حالة التظليل في لحظة معيّنة: الآية اللي بتتسمع، والكلمات (لو توقيت الكلمات
/// متاح ومحاذاته مقبولة).
class RecitationHighlight {
  const RecitationHighlight({
    this.ayah,
    this.wordRanges = const <({int start, int endExclusive})>[],
  });

  /// رقم الآية في السورة (١ إلى آخر السورة)، أو null لو مفيش توقيت.
  final int? ayah;

  /// مدى الكلمات المظللة داخل الآية، بترتيب نص التطبيق.
  final List<({int start, int endExclusive})> wordRanges;

  static const RecitationHighlight none = RecitationHighlight();

  bool get isEmpty => ayah == null;
}
