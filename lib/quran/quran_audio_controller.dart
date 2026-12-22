/// مشغّل التلاوة: بيربط الصوت بالتوقيت، ويطلّع التظليل الحقيقي.
///
/// الافتراضي تتبّع على مستوى الآية. تتبّع الكلمات موجود في الكود لكنه مقفول
/// افتراضيًا، لأن توقيت الكلمات في المصدر محسوب آليًا وممكن يغلط، ولازم يتأكد
/// بالسمع قبل ما يتفعّل. مفيش أي تظليل بيتولّد من غير توقيت حقيقي: لو السورة
/// مفيهاش توقيت، [hasTimings] بتبقى false والشاشة بتقول «بدون تتبع آية».
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'quran_audio_api.dart';
import 'quran_audio_catalogue.dart';
import 'quran_audio_downloads.dart';
import 'quran_models.dart';
import 'quran_timings.dart';

/// حالة التشغيل.
enum RecitationPlaybackStatus {
  /// واقف، مفيش حاجة محمّلة.
  idle,

  /// بيحمّل الصوت أو التوقيت.
  loading,

  /// شغّال.
  playing,

  /// واقف في نص السورة.
  paused,

  /// حصل خطأ.
  error,
}

/// وصف اللي بيتشغّل دلوقتي، عشان الإشعار وأزرار شاشة القفل تعرض اسم السورة والقارئ.
class AudioTrackInfo {
  const AudioTrackInfo({
    required this.surah,
    required this.surahName,
    required this.reciterName,
    this.ayah,
  });

  final int surah;
  final String surahName;
  final String reciterName;
  final int? ayah;
}

/// مخرج الصوت، مجرّد عشان الاختبارات تشتغل من غير منصّة.
abstract class AudioOutput {
  /// بيوصف اللي بيتشغّل دلوقتي. الافتراضي مفيش، فالمخارج البسيطة مش محتاجة تعمل حاجة.
  void describe(AudioTrackInfo info) {}

  /// يحمّل مصدر: رابط شبكة أو مسار ملف محلي.
  Future<void> setSource(String source);

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);

  /// موضع التشغيل الحالي.
  Stream<Duration> get positionStream;

  /// هل الصوت شغّال.
  Stream<bool> get playingStream;

  /// انتهاء الملف.
  Stream<void> get completedStream;

  Future<void> dispose();
}

/// تحكّم التلاوة في شاشة القراءة.
class QuranAudioController extends ChangeNotifier {
  QuranAudioController({
    required this.api,
    required this.output,
    required this.downloads,
  }) {
    _positionSub = output.positionStream.listen(_onPosition);
    _playingSub = output.playingStream.listen((bool playing) {
      if (_status == RecitationPlaybackStatus.loading) return;
      _status = playing ? RecitationPlaybackStatus.playing : RecitationPlaybackStatus.paused;
      notifyListeners();
    });
    _completedSub = output.completedStream.listen((_) {
      _status = RecitationPlaybackStatus.paused;
      _positionMs = _timings == null ? _positionMs : _lastTimingMs;
      notifyListeners();
    });
  }

  /// مصدر التلاوات.
  final QuranAudioApi api;

  /// مخرج الصوت.
  final AudioOutput output;

  /// سجل التنزيلات.
  final QuranAudioDownloads downloads;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<void>? _completedSub;

  /// هل تتبّع الكلمات مفعّل. مقفول افتراضيًا لحد ما يتأكد بالسمع.
  static bool wordHighlightEnabled = false;

  /// أقل نسبة محاذاة نقبلها لتظليل الكلمات في آية.
  static const double wordAlignmentThreshold = TimingAlignment.minimumRatio;

  QuranReciter _reciter = kDefaultReciter;
  int? _surah;
  RecitationPlaybackStatus _status = RecitationPlaybackStatus.idle;
  String? _error;
  int _positionMs = 0;
  String _surahName = '';
  int _lastTimingMs = 0;
  SurahTimings? _timings;
  Map<int, TimingAlignment> _alignments = const <int, TimingAlignment>{};
  RecitationHighlight _highlight = RecitationHighlight.none;
  bool _isLocalSource = false;

  QuranReciter get reciter => _reciter;
  int? get surah => _surah;
  RecitationPlaybackStatus get status => _status;
  String? get error => _error;
  int get positionMs => _positionMs;

  /// آخر لحظة في توقيت السورة (نهاية آخر آية)، أو null لو مفيش توقيت.
  /// بتُستخدم لعرض التقدّم، لأن مدة الملف نفسه مش معروفة قبل التحميل.
  int? get lastTimingEndMs {
    final SurahTimings? timings = _timings;
    if (timings == null || timings.ayahs.isEmpty) return null;
    return timings.ayahs.last.endMs;
  }

  /// هل التلاوة الحالية فيها توقيت حقيقي. لو false، الشاشة بتقول «بدون تتبع آية».
  bool get hasTimings => _timings?.hasAyahTimings ?? false;

  /// هل التظليل الحالي على مستوى الكلمة (مش الآية).
  bool get isWordLevel =>
      wordHighlightEnabled && (_timings?.hasWordTimings ?? false) && _alignments.isNotEmpty;

  RecitationHighlight get highlight => _highlight;

  /// هل الصوت بيتشغّل من ملف منزّل (بدون إنترنت).
  bool get isPlayingLocal => _isLocalSource;

  bool get isPlaying => _status == RecitationPlaybackStatus.playing;

  /// يغيّر القارئ. لو فيه سورة شغالة، بيوقفها.
  void setReciter(QuranReciter reciter) {
    if (reciter == _reciter) return;
    _reciter = reciter;
    unawaited(stop());
    notifyListeners();
  }

  /// يبدأ سورة: يحمّل التوقيت (منزّل الأول، بعدها الشبكة)، ويشغّل الصوت.
  ///
  /// [startAyah] اختياري: لو التوقيت متاح، بيبدأ من بداية الآية دي.
  Future<void> startSurah({
    required int surah,
    required List<Ayah> ayahs,
    int? startAyah,
    String? surahName,
  }) async {
    _surah = surah;
    if (surahName != null && surahName.isNotEmpty) _surahName = surahName;
    _status = RecitationPlaybackStatus.loading;
    _error = null;
    _positionMs = 0;
    _highlight = RecitationHighlight.none;
    notifyListeners();

    try {
      // التوقيت: منزّل أولًا (بيشتغل بدون إنترنت)، وبعده الشبكة.
      SurahTimings? stored = await downloads.localTimings(_reciter, surah);
      final SurahTimings fetched = stored ??
          await api.surahTimings(
            _reciter,
            surah,
            levels: wordHighlightEnabled
                ? const <TimingLevel>{TimingLevel.ayah, TimingLevel.word}
                : const <TimingLevel>{TimingLevel.ayah},
          );
      _timings = fetched.hasAyahTimings ? fetched : null;
      _alignments = _buildAlignments(_timings, ayahs);

      output.describe(
        AudioTrackInfo(
          surah: surah,
          surahName: _surahName,
          reciterName: _reciter.name,
          ayah: startAyah,
        ),
      );
      final String? localPath = downloads.localAudioPath(_reciter, surah);
      _isLocalSource = localPath != null;
      final String source = localPath ?? _reciter.surahAudioUrl(surah);
      await output.setSource(source);

      if (startAyah != null && _timings != null) {
        final AyahTiming? target = _timings!.ayahs
            .where((AyahTiming t) => t.ayah == startAyah)
            .cast<AyahTiming?>()
            .firstWhere((AyahTiming? t) => t != null, orElse: () => null);
        if (target != null) {
          await output.seek(Duration(milliseconds: target.startMs));
          _positionMs = target.startMs;
          _applyHighlight(target.startMs);
        }
      }

      await output.play();
      _status = RecitationPlaybackStatus.playing;
    } catch (error) {
      _status = RecitationPlaybackStatus.error;
      _error = error is QuranAudioException ? error.message : 'مش قادر أشغّل التلاوة.';
      _timings = null;
    }
    notifyListeners();
  }

  Future<void> togglePlay() async {
    if (_status == RecitationPlaybackStatus.playing) {
      await output.pause();
      _status = RecitationPlaybackStatus.paused;
      notifyListeners();
      return;
    }
    if (_status == RecitationPlaybackStatus.paused) {
      await output.play();
      _status = RecitationPlaybackStatus.playing;
      notifyListeners();
    }
  }

  /// ينقّل التشغيل لآية معيّنة.
  Future<void> seekToAyah(int ayah) async {
    final SurahTimings? timings = _timings;
    if (timings == null) return;
    for (final AyahTiming timing in timings.ayahs) {
      if (timing.ayah != ayah) continue;
      await output.seek(Duration(milliseconds: timing.startMs));
      _positionMs = timing.startMs;
      _applyHighlight(timing.startMs);
      notifyListeners();
      return;
    }
  }

  /// بينقل للآية اللي بعد اللي بتتسمع. بيرجع false لو إحنا في آخر السورة.
  Future<bool> skipToNextAyah() async {
    final SurahTimings? timings = _timings;
    if (timings == null || timings.ayahs.isEmpty) return false;
    final int current = _highlight.ayah ?? timings.ayahs.first.ayah;
    final AyahTiming? next = timings.ayahs
        .cast<AyahTiming?>()
        .firstWhere((AyahTiming? t) => t != null && t.ayah > current, orElse: () => null);
    if (next == null) return false;
    await seekToAyah(next.ayah);
    return true;
  }

  /// بينقل للآية اللي قبل اللي بتتسمع. بيرجع false لو إحنا في أول السورة.
  Future<bool> skipToPreviousAyah() async {
    final SurahTimings? timings = _timings;
    if (timings == null || timings.ayahs.isEmpty) return false;
    final int current = _highlight.ayah ?? timings.ayahs.first.ayah;
    AyahTiming? previous;
    for (final AyahTiming timing in timings.ayahs) {
      if (timing.ayah < current) previous = timing;
    }
    if (previous == null) return false;
    await seekToAyah(previous.ayah);
    return true;
  }

  Future<void> seekTo(int ms) async {
    await output.seek(Duration(milliseconds: ms));
    _positionMs = ms;
    _applyHighlight(ms);
    notifyListeners();
  }

  Future<void> stop() async {
    await output.pause();
    _status = RecitationPlaybackStatus.idle;
    _positionMs = 0;
    _highlight = RecitationHighlight.none;
    notifyListeners();
  }

  void _onPosition(Duration position) {
    final int ms = position.inMilliseconds;
    _positionMs = ms;
    if (_status == RecitationPlaybackStatus.playing ||
        _status == RecitationPlaybackStatus.paused) {
      _applyHighlight(ms);
      notifyListeners();
    }
  }

  /// يحسب التظليل من التوقيت الحقيقي فقط.
  void _applyHighlight(int ms) {
    final SurahTimings? timings = _timings;
    if (timings == null || !timings.hasAyahTimings) {
      _highlight = RecitationHighlight.none;
      return;
    }
    final AyahTiming? ayahTiming = timings.ayahAtOrLast(ms);
    if (ayahTiming != null && ayahTiming.ayah != _highlight.ayah) {
      output.describe(
        AudioTrackInfo(
          surah: _surah ?? 0,
          surahName: _surahName,
          reciterName: _reciter.name,
          ayah: ayahTiming.ayah,
        ),
      );
    }
    if (ayahTiming == null) {
      // وقفة بين آيتين: بنطفي التظليل، مش بنلفّق موضع.
      _highlight = RecitationHighlight.none;
      _lastTimingMs = ms;
      return;
    }
    _lastTimingMs = ms;

    final TimingAlignment? alignment = _alignments[ayahTiming.ayah];
    if (!wordHighlightEnabled ||
        !timings.hasWordTimings ||
        alignment == null ||
        !alignment.isUsable) {
      _highlight = RecitationHighlight(ayah: ayahTiming.ayah);
      return;
    }

    final List<WordTiming> sounding = timings.wordsAt(ms);
    final List<({int start, int endExclusive})> ranges = <({int start, int endExclusive})>[];
    for (final WordTiming word in sounding) {
      if (word.ayah != ayahTiming.ayah) continue;
      final ({int start, int endExclusive})? range = alignment.rangeOf(word.word);
      if (range != null) ranges.add(range);
    }
    _highlight = RecitationHighlight(ayah: ayahTiming.ayah, wordRanges: ranges);
  }

  /// يبني محاذاة كل آية بين كلمات المصدر وكلمات نص التطبيق.
  Map<int, TimingAlignment> _buildAlignments(SurahTimings? timings, List<Ayah> ayahs) {
    if (timings == null || !timings.hasWordTimings || timings.wordTexts.isEmpty) {
      return const <int, TimingAlignment>{};
    }
    final Map<int, TimingAlignment> result = <int, TimingAlignment>{};
    for (final Ayah ayah in ayahs) {
      final List<String>? sourceWords = timings.wordTexts[ayah.number];
      if (sourceWords == null) continue;
      final List<String> appWords = splitWords(ayah.text);
      result[ayah.number] = TimingAlignment.align(
        appWords: appWords,
        timingWords: sourceWords,
      );
    }
    return result;
  }

  /// تقسيم نص الآية لكلمات، بنفس طريقة العرض.
  static List<String> splitWords(String text) =>
      text.split(RegExp(r'\s+')).where((String word) => word.isNotEmpty).toList(growable: false);

  @override
  void dispose() {
    _positionSub?.cancel();
    _playingSub?.cancel();
    _completedSub?.cancel();
    unawaited(output.dispose());
    super.dispose();
  }
}
