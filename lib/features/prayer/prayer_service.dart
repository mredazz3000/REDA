import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_location.dart';
import 'prayer_models.dart';
import 'prayer_time.dart';

class PrayerException implements Exception {
  const PrayerException(this.message);
  final String message;
  @override
  String toString() => message;
}

String friendlyPrayerError(Object error) {
  if (error is PrayerException) return error.message;
  if (error is TimeoutException) return 'الخادم اتأخر في الرد. جرّب تحديث تاني.';
  if (error is http.ClientException) return 'مفيش اتصال بالإنترنت.';
  if (error is FormatException) return 'بيانات المواقيت وصلت بشكل غير متوقع.';
  return 'حصل خطأ وإحنا بنجيب المواقيت.';
}

/// Aladhan prayer times, cached separately for each selected city/location.
class PrayerService {
  PrayerService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const String _cacheKeyPrefix = 'reda_prayer_cache_v2_';
  static const String _legacyCacheKey = 'reda_prayer_cache';
  static const Duration _timeout = Duration(seconds: 20);

  static Uri uriFor(PrayerLocation location, {DateTime? at}) {
    final DateTime instant = at ?? DateTime.now();
    final int timestamp = instant.toUtc().millisecondsSinceEpoch ~/ 1000;
    return Uri.https('api.aladhan.com', '/v1/timings/$timestamp', <String, String>{
      'latitude': location.latitude.toStringAsFixed(5),
      'longitude': location.longitude.toStringAsFixed(5),
      'method': location.calculationMethodId.toString(),
    });
  }

  Future<PrayerTimes> fetch(PrayerLocation location, {DateTime? at}) async {
    final http.Response response = await _client
        .get(uriFor(location, at: at))
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw PrayerException('الخادم رد بخطأ ${response.statusCode}.');
    }
    final Map<String, dynamic> body = jsonDecode(response.body) as Map<String, dynamic>;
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
      city: location.displayName,
      countryCode: location.countryCode,
      latitude: location.latitude,
      longitude: location.longitude,
      locationKey: location.cacheKey,
      methodId: location.calculationMethodId,
      followsDevice: location.followsDevice,
    );
  }

  Future<void> save(PrayerTimes times) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_cacheKeyPrefix${times.locationKey}', jsonEncode(times.toJson()));
  }

  Future<PrayerTimes?> load(PrayerLocation location) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      String? raw = prefs.getString('$_cacheKeyPrefix${location.cacheKey}');
      if (raw == null && location.cacheKey == PrayerLocation.cairo.cacheKey) {
        raw = prefs.getString(_legacyCacheKey);
      }
      if (raw == null) return null;
      final PrayerTimes times = PrayerTimes.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (times.locationKey != location.cacheKey) return null;
      if (prefs.getString('$_cacheKeyPrefix${location.cacheKey}') == null) {
        await prefs.setString('$_cacheKeyPrefix${location.cacheKey}', jsonEncode(times.toJson()));
      }
      return times.relabeledFor(location);
    } catch (_) {
      return null;
    }
  }
}
