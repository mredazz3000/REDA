import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fasting_models.dart';

/// سجل الصيام محفوظ على الجهاز نفسه.
///
/// الشكل متفق عليه مع طبقة المزامنة: خريطتين JSON، واحدة للحالة
/// (`fasting.days`) وواحدة لختم وقت آخر تعديل (`fasting.stamps`). المفتاح في
/// الاتنين تاريخ `yyyy-MM-dd` بتقويم الجهاز، والقيمة في `days` حالة قصيرة.
///
/// كل كتابة لتاريخ بتزوّد ختم الوقت بتاعه في نفس اللحظة، عشان لو جهازين
/// عدّلوا نفس اليوم يبان مين الأحدث. مفيش حذف: «امسح تسجيل اليوم» بيكتب حالة
/// `cleared` وبيزوّد الختم، فمفيش يوم بيضيع من المزامنة.
///
/// الأسباب والملاحظات محلية بس، في مفتاح `fasting.details` منفصل، عشان
/// اتفاقية المزامنة تفضل زي ما هي بالظبط. لو اليوم اتمسح، التفاصيل بتتشال.
class FastingStore extends ChangeNotifier {
  FastingStore(this._prefs, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now {
    _load();
  }

  /// الحالات لكل تاريخ.
  static const String daysKey = 'fasting.days';

  /// ختم وقت آخر تعديل لكل تاريخ (مللي ثانية).
  static const String stampsKey = 'fasting.stamps';

  /// الأسباب والملاحظات — محلية، مش جزء من المزامنة.
  static const String detailsKey = 'fasting.details';

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  final Map<String, FastingState> _days = <String, FastingState>{};
  final Map<String, int> _stamps = <String, int>{};
  final Map<String, ({FastingReason? reason, String? note})> _details =
      <String, ({FastingReason? reason, String? note})>{};

  static Future<FastingStore> instance() async =>
      FastingStore(await SharedPreferences.getInstance());

  /// كل الأيام اللي ليها حالة، مرتبة من الأقدم للأحدث.
  List<FastingEntry> get entries {
    final List<FastingEntry> list = _days.entries
        .map((MapEntry<String, FastingState> row) => _entry(row.key))
        .whereType<FastingEntry>()
        .toList(growable: false);
    list.sort((FastingEntry a, FastingEntry b) => a.date.compareTo(b.date));
    return list;
  }

  /// عدد الأيام المسجّلة فعلاً (من غير الأيام الممسوحة).
  int get recordedCount =>
      _days.values.where((FastingState state) => state.isRecorded).length;

  /// عدد الأيام اللي ليها مفتاح في التخزين، بما فيها الممسوحة.
  int get storedCount => _days.length;

  FastingEntry? entryFor(DateTime date) => _entry(fastingDateKey(date));

  FastingEntry? _entry(String key) {
    final FastingState? state = _days[key];
    final DateTime? date = parseFastingDate(key);
    if (state == null || date == null) return null;
    final ({FastingReason? reason, String? note})? detail = _details[key];
    return FastingEntry(
      date: date,
      state: state,
      editedAt: DateTime.fromMillisecondsSinceEpoch(_stamps[key] ?? 0),
      reason: state == FastingState.exempt ? (detail?.reason ?? FastingReason.other) : null,
      note: detail?.note,
    );
  }

  /// بيسجّل يوم، وبيزوّد ختم وقته في نفس اللحظة.
  Future<void> setEntry(
    DateTime date, {
    required FastingState state,
    FastingReason? reason,
    String? note,
  }) async {
    final String key = fastingDateKey(fastingDateOnly(date));
    final String trimmedNote = note?.trim() ?? '';
    _days[key] = state;
    _stamps[key] = _clock().millisecondsSinceEpoch;
    if (state == FastingState.exempt || trimmedNote.isNotEmpty) {
      _details[key] = (
        reason: state == FastingState.exempt ? (reason ?? FastingReason.other) : null,
        note: trimmedNote.isEmpty ? null : trimmedNote,
      );
    } else {
      _details.remove(key);
    }
    notifyListeners();
    await _save();
  }

  /// بيمسح تسجيل يوم من غير ما يشيل المفتاح: بيكتب `cleared` وبيزوّد الختم.
  Future<void> clearEntry(DateTime date) =>
      setEntry(date, state: FastingState.cleared);

  /// بيمسح السجل كله بنفس الطريقة، يوم يوم.
  Future<void> clearAll() async {
    final List<String> keys = _days.keys.toList(growable: false);
    if (keys.isEmpty) return;
    final int now = _clock().millisecondsSinceEpoch;
    for (final String key in keys) {
      _days[key] = FastingState.cleared;
      _stamps[key] = now;
      _details.remove(key);
    }
    notifyListeners();
    await _save();
  }

  void _load() {
    _readStates(_prefs.getString(daysKey));
    _readStamps(_prefs.getString(stampsKey));
    _readDetails(_prefs.getString(detailsKey));
  }

  void _readStates(String? raw) {
    final Object? decoded = _decode(raw);
    if (decoded is! Map) return;
    decoded.forEach((Object? key, Object? value) {
      if (key is! String || value is! String) return;
      final FastingState? state = fastingStateFromKey(value);
      if (state == null || parseFastingDate(key) == null) return;
      _days[key] = state;
    });
  }

  void _readStamps(String? raw) {
    final Object? decoded = _decode(raw);
    if (decoded is! Map) return;
    decoded.forEach((Object? key, Object? value) {
      if (key is! String || value is! num) return;
      _stamps[key] = value.toInt();
    });
  }

  void _readDetails(String? raw) {
    final Object? decoded = _decode(raw);
    if (decoded is! Map) return;
    decoded.forEach((Object? key, Object? value) {
      if (key is! String || value is! Map) return;
      _details[key] = (
        reason: fastingReasonFromKey(value['r'] as String?),
        note: value['n'] is String ? value['n'] as String : null,
      );
    });
  }

  /// بيانات تالفة: بنتجاهلها بدل ما نكسر الشاشة.
  Object? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  Future<void> _save() async {
    await _prefs.setString(
      daysKey,
      jsonEncode(_days.map((String key, FastingState state) =>
          MapEntry<String, String>(key, state.storageKey))),
    );
    await _prefs.setString(stampsKey, jsonEncode(_stamps));
    await _prefs.setString(
      detailsKey,
      jsonEncode(_details.map(
        (String key, ({FastingReason? reason, String? note}) detail) =>
            MapEntry<String, Map<String, String?>>(key, <String, String?>{
          if (detail.reason != null) 'r': detail.reason!.storageKey,
          if (detail.note != null) 'n': detail.note,
        }),
      )),
    );
  }
}
