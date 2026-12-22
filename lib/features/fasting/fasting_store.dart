import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fasting_models.dart';

/// سجل الصيام محفوظ على الجهاز نفسه.
///
/// التخزين محلي بالكامل (SharedPreferences) ومفيش أي شبكة أو حساب، فالسجل
/// بيفضل موجود بعد قفل التطبيق وفتحه، وبيتمسح بس لما المستخدم يمسحه.
class FastingStore extends ChangeNotifier {
  FastingStore(this._prefs) {
    _load();
  }

  /// المفتاح اللي السجل بيتحفظ تحته. النسخة في الاسم عشان لو شكل البيانات
  /// اتغيّر يوم ما، القديم ما يتقراش غلط.
  static const String storageKey = 'fasting.entries.v1';

  final SharedPreferences _prefs;
  final Map<String, FastingEntry> _entries = <String, FastingEntry>{};

  /// الأيام المحفوظة، مرتبة من الأقدم للأحدث.
  List<FastingEntry> get entries {
    final List<FastingEntry> list = _entries.values.toList(growable: false);
    list.sort((FastingEntry a, FastingEntry b) => a.date.compareTo(b.date));
    return list;
  }

  int get recordedCount => _entries.length;

  FastingEntry? entryFor(DateTime date) => _entries[fastingDateKey(date)];

  static Future<FastingStore> instance() async =>
      FastingStore(await SharedPreferences.getInstance());

  void _load() {
    final String? raw = _prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      // بيانات تالفة: بنبدأ من سجل فاضي بدل ما نكسر الشاشة.
      return;
    }
    if (decoded is! List) return;
    for (final Object? row in decoded) {
      final FastingEntry? entry = FastingEntry.fromJson(row);
      if (entry != null) _entries[entry.key] = entry;
    }
  }

  /// بيسجّل يوم. [reason] بيتحفظ بس لما الحالة [FastingState.exempt].
  Future<void> setEntry(
    DateTime date, {
    required FastingState state,
    FastingReason? reason,
    String? note,
  }) async {
    final DateTime day = fastingDateOnly(date);
    final String trimmedNote = note?.trim() ?? '';
    _entries[fastingDateKey(day)] = FastingEntry(
      date: day,
      state: state,
      reason: state == FastingState.exempt ? (reason ?? FastingReason.other) : null,
      note: trimmedNote.isEmpty ? null : trimmedNote,
    );
    notifyListeners();
    await _save();
  }

  /// بيمسح تسجيل يوم واحد، وبيرجّع اليوم لحالة «مش مسجل».
  Future<void> clearEntry(DateTime date) async {
    if (_entries.remove(fastingDateKey(date)) == null) return;
    notifyListeners();
    await _save();
  }

  /// بيمسح السجل كله.
  Future<void> clearAll() async {
    if (_entries.isEmpty) return;
    _entries.clear();
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    final List<Map<String, Object?>> rows =
        entries.map((FastingEntry entry) => entry.toJson()).toList(growable: false);
    await _prefs.setString(storageKey, jsonEncode(rows));
  }
}
