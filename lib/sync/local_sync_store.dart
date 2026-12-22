/// القراءة والكتابة المحلية لبيانات المزامنة.
///
/// بيقرا من نفس المفاتيح اللي الشاشات بتحفظ فيها أصلاً، فالمزامنة إضافة
/// على التخزين المحلي مش بديل عنه.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'sync_models.dart';

class LocalSyncStore {
  LocalSyncStore(this._prefs);

  final SharedPreferences _prefs;

  static const String quranBookmarksKey = 'quran.bookmarks';
  static const String quranLastReadKey = 'quran.lastRead';
  static const String quranStampsKey = 'sync.quran.stamps';
  static const String quranLastReadAtKey = 'sync.quran.lastReadAt';
  static const String tasbihDaysKey = 'tasbih.days';
  static const String tasbihTargetKey = 'tasbih.target';
  static const String tasbihTargetAtKey = 'sync.tasbih.targetAt';
  static const String fastingDaysKey = 'fasting.days';
  static const String fastingStampsKey = 'fasting.stamps';
  static const String adhkarKey = 'adhkar.state';

  Map<String, dynamic> _json(String key) {
    final String? raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((Object? k, Object? v) => MapEntry<String, dynamic>(k.toString(), v));
      }
    } catch (_) {
      // بيانات قديمة أو تالفة: بنتجاهلها بدل ما نكسر المزامنة.
    }
    return <String, dynamic>{};
  }

  // ---------- القرآن ----------
  QuranSync readQuran() {
    final List<String> keys = _prefs.getStringList(quranBookmarksKey) ?? const <String>[];
    final Map<String, dynamic> stamps = _json(quranStampsKey);
    final int now = DateTime.now().millisecondsSinceEpoch;
    return QuranSync(
      bookmarks: <String, bool>{for (final String key in keys) key: true},
      bookmarkStamps: <String, int>{
        for (final String key in keys)
          key: stamps[key] is num ? (stamps[key] as num).toInt() : 0,
      },
      lastRead: _prefs.getString(quranLastReadKey),
      lastReadAt: _prefs.getInt(quranLastReadAtKey) ?? (keys.isEmpty ? 0 : now),
    );
  }

  Future<void> writeQuran(QuranSync value) async {
    await _prefs.setStringList(quranBookmarksKey, value.activeBookmarks);
    await _prefs.setString(quranStampsKey, jsonEncode(value.bookmarkStamps));
    final String? lastRead = value.lastRead;
    if (lastRead != null) await _prefs.setString(quranLastReadKey, lastRead);
    await _prefs.setInt(quranLastReadAtKey, value.lastReadAt);
  }

  // ---------- السبحة ----------
  TasbihSync readTasbih() => TasbihSync(
        days: _json(tasbihDaysKey)
            .map((String k, dynamic v) => MapEntry<String, int>(k, v is num ? v.toInt() : 0)),
        target: _prefs.getInt(tasbihTargetKey) ?? 33,
        targetAt: _prefs.getInt(tasbihTargetAtKey) ?? 0,
      );

  Future<void> writeTasbih(TasbihSync value) async {
    await _prefs.setString(tasbihDaysKey, jsonEncode(value.days));
    await _prefs.setInt(tasbihTargetKey, value.target);
    await _prefs.setInt(tasbihTargetAtKey, value.targetAt);
  }

  // ---------- الصيام ----------
  FastingSync readFasting() => FastingSync(
        days: _json(fastingDaysKey)
            .map((String k, dynamic v) => MapEntry<String, String>(k, v.toString())),
        stamps: _json(fastingStampsKey)
            .map((String k, dynamic v) => MapEntry<String, int>(k, v is num ? v.toInt() : 0)),
      );

  Future<void> writeFasting(FastingSync value) async {
    await _prefs.setString(fastingDaysKey, jsonEncode(value.days));
    await _prefs.setString(fastingStampsKey, jsonEncode(value.stamps));
  }

  // ---------- الأذكار ----------
  AdhkarSync readAdhkar() => AdhkarSync.fromJson(_json(adhkarKey));

  Future<void> writeAdhkar(AdhkarSync value) async {
    await _prefs.setString(adhkarKey, jsonEncode(value.toJson()));
  }
}
