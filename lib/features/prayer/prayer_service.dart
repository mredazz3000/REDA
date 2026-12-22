import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_models.dart';
import 'prayer_time.dart';

/// خطأ في جلب المواقيت، برسالة صالحة للعرض للمستخدم.
class PrayerException implements Exception {
  const PrayerException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// بيحوّل أي خطأ لرسالة عربية مفهومة.
String friendlyPrayerError(Object error) {
  if (error is PrayerException) return error.message;
  if (error is TimeoutException) return 'الخادم اتأخر في الرد. جرّب تحديث تاني.';
  if (error is http.ClientException) return 'مفيش اتصال بالإنترنت.';
  if (error is FormatException) return 'بيانات المواقيت وصلت بشكل غير متوقع.';
  return 'حصل خطأ وإحنا بنجيب المواقيت.';
}

/// مصدر مواقيت الصلاة: Aladhan API مع نسخة محفوظة على الجهاز للعمل بدون إنترنت.
class PrayerService {
  PrayerService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _cacheKey = 'reda_prayer_cache';

  static Uri get uri => Uri.https('api.aladhan.com', '/v1/timingsByCity', <String, String>{
        'city': 'Cairo',
        'country': 'Egypt',
        'method': '5',
      });

  Future<PrayerTimes> fetch() async {
    final http.Response res = await _client
        .get(uri)
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw PrayerException('الخادم رد بخطأ ${res.statusCode}.');
    }
    final Map<String, dynamic> body = jsonDecode(res.body) as Map<String, dynamic>;
    final Map<String, dynamic> data = body['data'] as Map<String, dynamic>;
    final Map<String, dynamic> timings = data['timings'] as Map<String, dynamic>;
    final Map<String, dynamic> date = data['date'] as Map<String, dynamic>;
    final Map<String, dynamic> hijri = date['hijri'] as Map<String, dynamic>;

    final Map<String, String> clean = <String, String>{};
    for (final ({String key, String name}) prayer in kPrayers) {
      final String raw = timings[prayer.key] as String;
      clean[prayer.key] = raw.substring(0, 5);
    }

    return PrayerTimes(
      timings: clean,
      hijri: hijriToArabic(hijri['date'] as String),
      city: 'القاهرة',
    );
  }

  Future<void> save(PrayerTimes times) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(times.toJson()));
  }

  Future<PrayerTimes?> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      return PrayerTimes.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
