import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_data.dart';

/// عدّاد الأذكار، بيتحفظ على الجهاز وبيتصفّر لوحده مع بداية يوم جديد.
class AdhkarStore extends ChangeNotifier {
  AdhkarStore(this._prefs) {
    _load();
  }

  static const String _key = 'adhkar.state';
  static AdhkarStore? _cached;

  final SharedPreferences _prefs;
  final Map<String, int> _counts = <String, int>{};
  String _day = '';

  static Future<AdhkarStore> instance() async {
    final AdhkarStore? cached = _cached;
    if (cached != null) return cached;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return _cached ??= AdhkarStore(prefs);
  }

  @visibleForTesting
  static void resetForTest() {
    _cached = null;
  }

  static String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String get today => _dateKey(DateTime.now());

  void _load() {
    _day = today;
    final String? raw = _prefs.getString(_key);
    if (raw == null) return;
    try {
      final Map<String, dynamic> data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['day'] != _day) return;
      final Map<String, dynamic> counts = data['counts'] as Map<String, dynamic>;
      counts.forEach((String id, dynamic value) {
        if (value is num) _counts[id] = value.toInt();
      });
    } catch (_) {
      // بيانات قديمة أو تالفة: بنبدأ من الصفر بدل ما التطبيق يقع.
      _counts.clear();
    }
  }

  int countOf(String id) => _counts[id] ?? 0;

  bool isDone(Dhikr dhikr) => countOf(dhikr.id) >= dhikr.target;

  int doneCount(AdhkarCategory category) =>
      category.items.where(isDone).length;

  /// بيزوّد العداد مرة، وبيقف عند العدد المسنون.
  Future<void> increment(Dhikr dhikr) async {
    if (_day != today) {
      _counts.clear();
      _day = today;
    }
    final int current = countOf(dhikr.id);
    if (current >= dhikr.target) return;
    _counts[dhikr.id] = current + 1;
    notifyListeners();
    await _save();
  }

  Future<void> resetAll() async {
    _counts.clear();
    _day = today;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    await _prefs.setString(
      _key,
      jsonEncode(<String, dynamic>{'day': _day, 'counts': _counts}),
    );
  }
}
