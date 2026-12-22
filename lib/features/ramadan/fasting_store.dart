/// سجل الصيام: يوم واحد لكل مفتاح، والحالة والوقت اللي اتغيّرت فيه.
///
/// الشكل ده هو نفسه اللي بيتزامن (lib/sync/sync_models.dart — FastingSync):
/// days: «سنة-شهر-يوم» → fasted / missed / exempt
/// stamps: نفس المفاتيح → وقت آخر تعديل بالميلي ثانية
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حالة يوم صيام.
enum FastingDay {
  /// صام.
  fasted,

  /// ماصامش.
  missed,

  /// معذور (سفر أو مرض).
  exempt;

  String get code => name;

  static FastingDay? fromCode(String code) {
    for (final FastingDay day in FastingDay.values) {
      if (day.code == code) return day;
    }
    return null;
  }
}

class FastingStore extends ChangeNotifier {
  FastingStore(this._prefs) {
    _load();
  }

  static const String daysKey = 'fasting.days';
  static const String stampsKey = 'fasting.stamps';

  final SharedPreferences _prefs;
  final Map<String, FastingDay> _days = <String, FastingDay>{};
  final Map<String, int> _stamps = <String, int>{};

  static FastingStore? _cached;

  static Future<FastingStore> instance() async {
    final FastingStore? cached = _cached;
    if (cached != null) return cached;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return _cached ??= FastingStore(prefs);
  }

  @visibleForTesting
  static void resetForTest() {
    _cached = null;
  }

  Map<String, FastingDay> get days => Map<String, FastingDay>.unmodifiable(_days);

  FastingDay? statusOf(String day) => _days[day];

  static String keyFor(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  void _load() {
    _days.clear();
    _stamps.clear();
    try {
      final Object? rawDays = jsonDecode(_prefs.getString(daysKey) ?? '{}');
      if (rawDays is Map) {
        rawDays.forEach((Object? key, Object? value) {
          final FastingDay? day = FastingDay.fromCode(value.toString());
          if (day != null) _days[key.toString()] = day;
        });
      }
      final Object? rawStamps = jsonDecode(_prefs.getString(stampsKey) ?? '{}');
      if (rawStamps is Map) {
        rawStamps.forEach((Object? key, Object? value) {
          if (value is num) _stamps[key.toString()] = value.toInt();
        });
      }
    } catch (_) {
      // سجل قديم أو تالف: بنبدأ فاضي بدل ما نكسر الشاشة.
    }
  }

  /// بيسجل حالة اليوم. كل كتابة بترفع بصمة اليوم، وده اللي بيحل تعارض
  /// جهازين على نفس اليوم.
  Future<void> setStatus(DateTime date, FastingDay status) async {
    final String key = keyFor(date);
    _days[key] = status;
    _stamps[key] = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    await _prefs.setString(
      daysKey,
      jsonEncode(<String, String>{
        for (final MapEntry<String, FastingDay> entry in _days.entries) entry.key: entry.value.code,
      }),
    );
    await _prefs.setString(stampsKey, jsonEncode(_stamps));
  }
}
