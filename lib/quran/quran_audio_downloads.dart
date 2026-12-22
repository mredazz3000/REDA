/// تنزيل تلاوة سورة كاملة مع توقيتاتها، وحساب المساحة، والحذف.
///
/// التنزيل اختياري: التشغيل الافتراضي بثّ من الشبكة. لما المستخدم ينزّل سورة،
/// بنحفظ ملف الصوت وملف التوقيتات جنبه، فالتظليل يفضل شغال بدون إنترنت.
///
/// مفيش تنزيل بيحصل من غير ما المستخدم يشوف: كل سورة بتنزل لوحدها بطلب منه،
/// والمجموع الكلي بيظهر في شاشة التنزيلات، ولو المجموع قرّب من الحد المسموح
/// بنرفض التنزيل ونقول السبب.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../app/connection_guard.dart';
import 'quran_audio_api.dart';
import 'quran_audio_catalogue.dart';
import 'quran_timings.dart';

/// حالة تنزيل سورة واحدة في تلاوة واحدة.
enum DownloadStatus {
  /// مش منزّلة.
  none,

  /// جاري التنزيل.
  downloading,

  /// منزّلة وجاهزة للاستخدام بدون إنترنت.
  ready,

  /// فشل التنزيل.
  failed,
}

/// سورة منزّلة.
@immutable
class DownloadedRecitation {
  const DownloadedRecitation({
    required this.reciterCode,
    required this.reciterName,
    required this.surah,
    required this.audioPath,
    required this.timingsPath,
    required this.audioBytes,
    required this.timingsBytes,
    required this.hasTimings,
    required this.savedAtMs,
  });

  final String reciterCode;
  final String reciterName;
  final int surah;
  final String audioPath;
  final String? timingsPath;
  final int audioBytes;
  final int timingsBytes;

  /// هل الملف ده معاه توقيتات حقيقية.
  final bool hasTimings;
  final int savedAtMs;

  int get totalBytes => audioBytes + timingsBytes;

  String get key => '$reciterCode/$surah';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'reciterCode': reciterCode,
        'reciterName': reciterName,
        'surah': surah,
        'audioPath': audioPath,
        'timingsPath': timingsPath,
        'audioBytes': audioBytes,
        'timingsBytes': timingsBytes,
        'hasTimings': hasTimings,
        'savedAtMs': savedAtMs,
      };

  static DownloadedRecitation? fromJson(Map<String, dynamic> json) {
    final String? reciterCode = json['reciterCode'] as String?;
    final String? audioPath = json['audioPath'] as String?;
    final Object? surah = json['surah'];
    if (reciterCode == null || audioPath == null || surah is! num) return null;
    return DownloadedRecitation(
      reciterCode: reciterCode,
      reciterName: (json['reciterName'] as String?) ?? reciterCode,
      surah: surah.toInt(),
      audioPath: audioPath,
      timingsPath: json['timingsPath'] as String?,
      audioBytes: (json['audioBytes'] as num?)?.toInt() ?? 0,
      timingsBytes: (json['timingsBytes'] as num?)?.toInt() ?? 0,
      hasTimings: json['hasTimings'] as bool? ?? false,
      savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// تنزيل ملف من الشبكة، مجرّد عشان الاختبارات تحل محله.
typedef AudioBytesFetcher = Future<List<int>> Function(
  Uri uri, {
  void Function(int received, int? total)? onProgress,
});

/// سجل التنزيلات: الحالة، المساحة، والحذف.
class QuranAudioDownloads extends ChangeNotifier {
  QuranAudioDownloads({
    required this.rootDirectory,
    required this.api,
    AudioBytesFetcher? fetcher,
    ConnectionProbe? connection,
  })  : _fetcher = fetcher ?? _defaultFetcher,
        _connection = connection ?? const DeviceConnectionProbe();

  /// المجلد اللي بيتحفظ فيه كل حاجة.
  final Directory rootDirectory;
  /// مصدر التلاوات.
  final QuranAudioApi api;
  final AudioBytesFetcher _fetcher;

  /// اللي بنسأله قبل أي تنزيل: واي فاي، بيانات موبايل، ولا مفيش نت.
  final ConnectionProbe _connection;

  /// سقف المساحة اللي التنزيلات ممكن توصلها قبل ما نرفض.
  static const int capBytes = 1500 * 1024 * 1024;

  static const String _indexFileName = 'downloads.json';

  final Map<String, DownloadedRecitation> _entries = <String, DownloadedRecitation>{};
  final Set<String> _inFlight = <String>{};
  final Map<String, double> _progress = <String, double>{};
  final Map<String, String> _errors = <String, String>{};
  final Map<String, String> _notices = <String, String>{};
  bool _loaded = false;

  bool get isLoaded => _loaded;

  List<DownloadedRecitation> get entries {
    final List<DownloadedRecitation> list = _entries.values.toList()
      ..sort((DownloadedRecitation a, DownloadedRecitation b) {
        final int byReciter = a.reciterName.compareTo(b.reciterName);
        return byReciter != 0 ? byReciter : a.surah.compareTo(b.surah);
      });
    return list;
  }

  /// مجموع المساحة اللي التنزيلات واخداها.
  int get totalBytes =>
      _entries.values.fold<int>(0, (int sum, DownloadedRecitation e) => sum + e.totalBytes);

  DownloadStatus statusOf(QuranReciter reciter, int surah) {
    final String key = _key(reciter, surah);
    if (_inFlight.contains(key)) return DownloadStatus.downloading;
    if (_entries.containsKey(key)) return DownloadStatus.ready;
    if (_errors.containsKey(key)) return DownloadStatus.failed;
    return DownloadStatus.none;
  }

  /// تقدّم التنزيل من ٠ لـ ١، أو null لو مش بينزل.
  double? progressOf(QuranReciter reciter, int surah) => _progress[_key(reciter, surah)];

  String? errorOf(QuranReciter reciter, int surah) => _errors[_key(reciter, surah)];

  /// رسالة عادية (مش خطأ) عن آخر محاولة تنزيل، زي «مفيش تنزيل، محتاجة واي فاي».
  String? noticeOf(QuranReciter reciter, int surah) => _notices[_key(reciter, surah)];

  /// طلب تنزيل من الواجهة: بيسأل عن نوع الاتصال الأول.
  ///
  /// بيرجع [DownloadStart.needsWifi] من غير ما يبدأ أي تنزيل لو الاتصال مش
  /// واي فاي، والواجهة بتسأل المستخدم ساعتها. مفيش تنزيل على بيانات الموبايل
  /// غير بـ[downloadOnMobileData].
  Future<DownloadStart> requestDownload(QuranReciter reciter, int surah) async {
    final String key = _key(reciter, surah);
    if (_inFlight.contains(key)) return DownloadStart.busy;
    final ConnectionKind connection = await _connection.check();
    if (connection != ConnectionKind.wifi) return DownloadStart.needsWifi;
    // السؤال حصل حالاً، فالتنزيل بيكمّل من غير ما يسأل تاني.
    unawaited(download(reciter, surah, allowMobileData: true));
    return DownloadStart.started;
  }

  /// تنزيل على بيانات الموبايل، بعد ما المستخدم وافق عليه بنفسه.
  Future<void> downloadOnMobileData(QuranReciter reciter, int surah) {
    return download(reciter, surah, allowMobileData: true);
  }

  /// المستخدم رفض التنزيل على البيانات: مفيش تنزيل، والتلاوة بيفضل مش منزّلة.
  void declineDownload(QuranReciter reciter, int surah) {
    final String key = _key(reciter, surah);
    _notices[key] = 'مفيش تنزيل. التلاوة محتاجة واي فاي، أو موافقة منك على التنزيل بالبيانات.';
    notifyListeners();
  }

  /// حجم السورة التقريبي من المصدر، عشان يتقال قبل ما المستخدم يوافق على
  /// التنزيل على البيانات. بيرجع null لو المصدر ما ردّش.
  Future<int?> estimatedBytesFor(QuranReciter reciter, int surah) async {
    try {
      final SurahAudioInfo info = await api.surahAudio(reciter, surah);
      return info.bytes;
    } catch (_) {
      return null;
    }
  }

  String _key(QuranReciter reciter, int surah) => '${reciter.code}/$surah';

  Future<File> _indexFile() async =>
      File('${rootDirectory.path}/$_indexFileName');

  /// يقرأ سجل التنزيلات من القرص. بيتنادى مرة عند فتح الشاشة.
  Future<void> load() async {
    if (_loaded) return;
    await rootDirectory.create(recursive: true);
    final File index = await _indexFile();
    if (await index.exists()) {
      try {
        final Object? decoded = jsonDecode(await index.readAsString());
        if (decoded is List) {
          for (final dynamic item in decoded) {
            if (item is! Map<String, dynamic>) continue;
            final DownloadedRecitation? entry = DownloadedRecitation.fromJson(item);
            if (entry == null) continue;
            // الملف اللي المستخدم مسحه من بره التطبيق بيتشال من السجل.
            if (!await File(entry.audioPath).exists()) continue;
            _entries[entry.key] = entry;
          }
        }
      } on FormatException {
        // سجل تالف: بنبدأ من جديد بدل ما الشاشة تقف.
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _saveIndex() async {
    final File index = await _indexFile();
    await index.writeAsString(jsonEncode(
      _entries.values.map((DownloadedRecitation e) => e.toJson()).toList(),
    ));
  }

  /// ينزّل سورة كاملة (صوت + توقيتات) ويعرض تقدّم.
  ///
  /// الحماية مش في الشاشة بس: أي تنزيل من غير [allowMobileData] بيتأكد إن
  /// الاتصال واي فاي، ولو مش كده مفيش تنزيل خالص.
  ///
  /// بيرمي [QuranAudioException] لو المساحة هتتعدّى الحد أو المصدر رفض.
  Future<void> download(
    QuranReciter reciter,
    int surah, {
    bool allowMobileData = false,
  }) async {
    final String key = _key(reciter, surah);
    if (_inFlight.contains(key)) return;
    if (!allowMobileData) {
      final ConnectionKind connection = await _connection.check();
      if (connection != ConnectionKind.wifi) {
        _notices[key] = connectionRefusalMessage(connection, 'التلاوة');
        notifyListeners();
        return;
      }
    }
    _inFlight.add(key);
    _errors.remove(key);
    _notices.remove(key);
    _progress[key] = 0;
    notifyListeners();

    try {
      final SurahAudioInfo info = await api.surahAudio(reciter, surah);
      final int estimated = info.bytes ?? 4 * 1024 * 1024;
      if (totalBytes + estimated > capBytes) {
        throw const QuranAudioException(
          'مساحة التنزيلات قرّبت من الحد. امسح تلاوة قديمة الأول.',
        );
      }

      final Directory folder = Directory('${rootDirectory.path}/${reciter.reciterCode}');
      await folder.create(recursive: true);
      final String stem = '${reciter.recitationCode}-${surah.toString().padLeft(3, '0')}';
      final File audioFile = File('${folder.path}/$stem.mp3');
      final File timingsFile = File('${folder.path}/$stem.timings.json');

      final List<int> audio = await _fetcher(
        Uri.parse(info.url),
        onProgress: (int received, int? total) {
          final int? expected = total ?? info.bytes;
          if (expected == null || expected <= 0) return;
          _progress[key] = (received / expected).clamp(0.0, 1.0);
          notifyListeners();
        },
      );
      if (audio.isEmpty) {
        throw const QuranAudioException('الملف الصوتي نزل فاضي.');
      }
      await audioFile.writeAsBytes(audio, flush: true);

      // التوقيتات بتنزل مع الصوت، وبنسجّل الحقيقة: هل فيه توقيت حقيقي ولا لأ.
      int timingsBytes = 0;
      bool hasTimings = false;
      final SurahTimings timings = await api.surahTimings(
        reciter,
        surah,
        levels: info.levels,
      );
      if (timings.hasAyahTimings) {
        final String payload = jsonEncode(<String, dynamic>{
          'surah': surah,
          'reciterCode': reciter.code,
          'level': timings.level.name,
          'ayahs': timings.ayahs
              .map((AyahTiming a) => <int>[a.ayah, a.startMs, a.endMs])
              .toList(),
          'words': timings.words
              .map((WordTiming w) => <int>[w.ayah, w.word, w.startMs, w.endMs, w.occurrence])
              .toList(),
          'complete': timings.complete,
          'estimated': timings.estimated,
        });
        await timingsFile.writeAsString(payload);
        timingsBytes = payload.length;
        hasTimings = true;
      } else if (await timingsFile.exists()) {
        await timingsFile.delete();
      }

      _entries[key] = DownloadedRecitation(
        reciterCode: reciter.code,
        reciterName: reciter.name,
        surah: surah,
        audioPath: audioFile.path,
        timingsPath: hasTimings ? timingsFile.path : null,
        audioBytes: audio.length,
        timingsBytes: timingsBytes,
        hasTimings: hasTimings,
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      await _saveIndex();
    } catch (error) {
      _errors[key] = _describe(error);
      rethrow;
    } finally {
      _inFlight.remove(key);
      _progress.remove(key);
      notifyListeners();
    }
  }

  /// يحذف سورة منزّلة وكل ملفاتها.
  Future<void> delete(QuranReciter reciter, int surah) async {
    final String key = _key(reciter, surah);
    final DownloadedRecitation? entry = _entries.remove(key);
    _errors.remove(key);
    _notices.remove(key);
    if (entry != null) {
      for (final String? path in <String?>[entry.audioPath, entry.timingsPath]) {
        if (path == null) continue;
        final File file = File(path);
        if (await file.exists()) await file.delete();
      }
      await _saveIndex();
    }
    notifyListeners();
  }

  /// مسار ملف الصوت المنزّل، أو null.
  String? localAudioPath(QuranReciter reciter, int surah) =>
      _entries[_key(reciter, surah)]?.audioPath;

  /// توقيتات سورة منزّلة، مقروءة من القرص بدون إنترنت.
  Future<SurahTimings?> localTimings(QuranReciter reciter, int surah) async {
    final DownloadedRecitation? entry = _entries[_key(reciter, surah)];
    final String? path = entry?.timingsPath;
    if (path == null) return null;
    final File file = File(path);
    if (!await file.exists()) return null;
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      final List<AyahTiming> ayahs = <AyahTiming>[
        for (final dynamic raw in (decoded['ayahs'] as List<dynamic>? ?? const <dynamic>[]))
          if (raw is List && raw.length >= 3)
            AyahTiming(
              ayah: (raw[0] as num).toInt(),
              startMs: (raw[1] as num).toInt(),
              endMs: (raw[2] as num).toInt(),
            ),
      ];
      final List<WordTiming> words = <WordTiming>[
        for (final dynamic raw in (decoded['words'] as List<dynamic>? ?? const <dynamic>[]))
          if (raw is List && raw.length >= 4)
            WordTiming(
              ayah: (raw[0] as num).toInt(),
              word: (raw[1] as num).toInt(),
              startMs: (raw[2] as num).toInt(),
              endMs: (raw[3] as num).toInt(),
              occurrence: raw.length > 4 ? (raw[4] as num).toInt() : 1,
            ),
      ];
      if (ayahs.isEmpty) return null;
      return SurahTimings(
        surah: surah,
        reciterCode: reciter.code,
        level: words.isEmpty ? TimingLevel.ayah : TimingLevel.word,
        ayahs: ayahs,
        words: words,
        complete: decoded['complete'] as bool? ?? true,
      );
    } on FormatException {
      return null;
    }
  }

  static String _describe(Object error) {
    if (error is QuranAudioException) return error.message;
    if (error is SocketException) return 'مفيش اتصال بالإنترنت.';
    return 'التنزيل مكملش. جرّب تاني.';
  }

  static Future<List<int>> _defaultFetcher(
    Uri uri, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final HttpClient client = HttpClient();
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        throw QuranAudioException(
          'الملف الصوتي مش متاح (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
      final int? total = response.contentLength >= 0 ? response.contentLength : null;
      final List<int> bytes = <int>[];
      await for (final List<int> chunk in response) {
        bytes.addAll(chunk);
        onProgress?.call(bytes.length, total);
      }
      return bytes;
    } finally {
      client.close();
    }
  }
}
