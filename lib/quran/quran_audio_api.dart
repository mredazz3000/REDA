/// عميل واجهة mp3quran.net v4.
///
/// المصدر: https://api.mp3quran.net/v4 — المستندات https://docs.mp3quran.net/
/// الواجهة مجانية وبدون مفتاح، وموقع mp3quran بيسمح صراحةً باستخدام المواد
/// والروابط (https://www.mp3quran.net/privacy-en.html، قسم Copyrights).
///
/// كل استدعاء هنا بيرجّع بيانات حقيقية من المصدر؛ مفيش أي توقيت بيتولّد محليًا.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'quran_audio_catalogue.dart';
import 'quran_timings.dart';

/// بيانات صوت سورة واحدة في تلاوة: الرابط، الحجم إن وُجد، ومستويات التوقيت
/// المتاحة للملف ده.
class SurahAudioInfo {
  const SurahAudioInfo({
    required this.url,
    required this.levels,
    this.bytes,
  });

  final String url;
  final Set<TimingLevel> levels;
  final int? bytes;

  bool get hasAyahTimings => levels.contains(TimingLevel.ayah);
  bool get hasWordTimings => levels.contains(TimingLevel.word);
}

/// أخطاء المصدر بشكل مفهوم للواجهة.
class QuranAudioException implements Exception {
  const QuranAudioException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'QuranAudioException($statusCode): $message';
}

/// واجهة المصدر، مجرّدة عشان الاختبارات تقدر تحل محلها.
abstract class QuranAudioApi {
  /// بيانات صوت السورة ومستويات التوقيت المتاحة.
  Future<SurahAudioInfo> surahAudio(QuranReciter reciter, int surah);

  /// توقيتات السورة. لو التلاوة مفيهاش توقيت، بترجّع توقيتات فاضية
  /// ([SurahTimings.hasAyahTimings] = false) من غير ما ترمي استثناء.
  Future<SurahTimings> surahTimings(
    QuranReciter reciter,
    int surah, {
    Set<TimingLevel> levels,
  });

  void close();
}

/// تنفيذ [QuranAudioApi] على mp3quran v4.
class Mp3QuranApi implements QuranAudioApi {
  Mp3QuranApi({http.Client? client, this.baseUrl = 'https://api.mp3quran.net/v4'})
      : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  static const Duration _timeout = Duration(seconds: 20);

  @override
  Future<SurahAudioInfo> surahAudio(QuranReciter reciter, int surah) async {
    final Map<String, dynamic> body =
        await _getJson('$baseUrl/recitations/${reciter.code}/surahs/$surah');
    return parseSurahAudio(body);
  }

  @override
  Future<SurahTimings> surahTimings(
    QuranReciter reciter,
    int surah, {
    Set<TimingLevel> levels = const <TimingLevel>{TimingLevel.ayah},
  }) async {
    // توقيت الآيات هو الأساس: بيتستخدم للتظليل وللتمرير، ولازم في كل الأحوال.
    final Map<String, dynamic>? ayahBody = await _getJsonOrNull(
      '$baseUrl/recitations/${reciter.code}/surahs/$surah/ayah-timings',
    );
    if (ayahBody == null) {
      return SurahTimings.none(surah, reciter.code);
    }
    final SurahTimings ayahTimings = SurahTimings.fromAyahJson(
      ayahBody,
      surah: surah,
      reciterCode: reciter.code,
    );
    if (!ayahTimings.hasAyahTimings) {
      return SurahTimings.none(surah, reciter.code);
    }
    if (!levels.contains(TimingLevel.word)) {
      return ayahTimings;
    }

    final Map<String, dynamic>? wordBody = await _getJsonOrNull(
      '$baseUrl/recitations/${reciter.code}/surahs/$surah/word-timings?include=text',
    );
    if (wordBody == null) return ayahTimings;

    final SurahTimings withWords = SurahTimings.fromWordJson(
      wordBody,
      surah: surah,
      reciterCode: reciter.code,
      ayahTimings: ayahTimings.ayahs,
    );
    return withWords.hasWordTimings ? withWords : ayahTimings;
  }

  @override
  void close() => _client.close();

  Future<Map<String, dynamic>> _getJson(String url) async {
    final Map<String, dynamic>? body = await _getJsonOrNull(url);
    if (body == null) {
      throw QuranAudioException('مفيش رد من مصدر التلاوات.', statusCode: 404);
    }
    return body;
  }

  Future<Map<String, dynamic>?> _getJsonOrNull(String url) async {
    try {
      final http.Response response =
          await _client.get(Uri.parse(url)).timeout(_timeout);
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) {
        throw QuranAudioException(
          'المصدر رجّع خطأ ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }
      final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['error'] != null) return null;
      return decoded;
    } on TimeoutException {
      throw const QuranAudioException('المصدر اتأخر في الرد.');
    }
  }

  /// يقرأ رد `/surahs/{n}`: رابط الملف ومستويات التوقيت.
  static SurahAudioInfo parseSurahAudio(Map<String, dynamic> json) {
    final Map<String, dynamic> data =
        (json['data'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final Map<String, dynamic> files =
        (data['files'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final Map<String, dynamic> original =
        (files['original'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final String? url = original['url'] as String?;
    if (url == null || url.isEmpty) {
      throw const QuranAudioException('السورة دي مش متاحة بصوت في التلاوة دي.');
    }
    final List<dynamic> rawLevels =
        (data['timings'] as List<dynamic>?) ?? const <dynamic>[];
    final Set<TimingLevel> levels = <TimingLevel>{
      for (final dynamic level in rawLevels)
        if (level == 'ayah')
          TimingLevel.ayah
        else if (level == 'word')
          TimingLevel.word,
    };
    final Object? bytes = original['bytes'];
    return SurahAudioInfo(
      url: url,
      levels: levels,
      bytes: bytes is num ? bytes.toInt() : int.tryParse('$bytes'),
    );
  }
}
