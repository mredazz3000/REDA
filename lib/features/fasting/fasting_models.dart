/// نماذج سجل الصيام.
///
/// الحالات هنا **تسجيل** وليست حكمًا: التطبيق بيحفظ اللي المستخدم اختاره
/// بنفسه، ومش بيقول إيه المطلوب شرعًا ولا بيحكم على الأعذار. عشان كده
/// الأسماء كلها وصفية: «صمت» و«ما صمتش» و«ما صمتش لسبب».
library;

/// حالة اليوم الواحد في السجل.
enum FastingState {
  /// المستخدم سجّل إنه صام اليوم ده.
  fasted,

  /// المستخدم سجّل إنه ما صامش، من غير سبب.
  notFasted,

  /// المستخدم سجّل إنه ما صامش، واختار السبب اللي يناسبه من القايمة.
  exempt,
}

extension FastingStateText on FastingState {
  /// الوصف الكامل: «صمت» / «ما صمتش» / «ما صمتش لسبب».
  String get label {
    switch (this) {
      case FastingState.fasted:
        return 'صمت';
      case FastingState.notFasted:
        return 'ما صمتش';
      case FastingState.exempt:
        return 'ما صمتش لسبب';
    }
  }

  /// وصف قصير للمفتاح (legend) والشبكة.
  String get shortLabel {
    switch (this) {
      case FastingState.fasted:
        return 'صمت';
      case FastingState.notFasted:
        return 'ما صمتش';
      case FastingState.exempt:
        return 'بسبب';
    }
  }

  /// المفتاح اللي بيتحفظ في التخزين المحلي.
  String get storageKey {
    switch (this) {
      case FastingState.fasted:
        return 'fasted';
      case FastingState.notFasted:
        return 'notFasted';
      case FastingState.exempt:
        return 'exempt';
    }
  }

}

/// بيقرأ حالة محفوظة. بيرجّع `null` لو المفتاح مش معروف.
FastingState? fastingStateFromKey(String? key) {
  for (final FastingState state in FastingState.values) {
    if (state.storageKey == key) return state;
  }
  return null;
}

/// الأسباب اللي المستخدم بيختار منها لما يسجّل إنه ما صامش لسبب.
///
/// دي قايمة وصفية للأسباب الشائعة اللي الناس بتسجّلها بنفسها، مش فتوى ولا
/// حكم على أي حالة. اللي مش لاقي حالته بيختار «سبب تاني» ويكتبه بكلامه.
enum FastingReason {
  illness,
  travel,
  menstruation,
  pregnancyOrNursing,
  other,
}

extension FastingReasonText on FastingReason {
  String get label {
    switch (this) {
      case FastingReason.illness:
        return 'مرض';
      case FastingReason.travel:
        return 'سفر';
      case FastingReason.menstruation:
        return 'دورة شهرية';
      case FastingReason.pregnancyOrNursing:
        return 'حمل أو رضاعة';
      case FastingReason.other:
        return 'سبب تاني';
    }
  }

  String get storageKey => name;

}

/// بيقرأ سبب محفوظ. بيرجّع `null` لو المفتاح مش معروف.
FastingReason? fastingReasonFromKey(String? key) {
  if (key == null) return null;
  for (final FastingReason reason in FastingReason.values) {
    if (reason.storageKey == key) return reason;
  }
  return null;
}

/// يوم واحد محفوظ في السجل.
class FastingEntry {
  const FastingEntry({
    required this.date,
    required this.state,
    this.reason,
    this.note,
  });

  /// التاريخ من غير وقت (السنة والشهر واليوم بس).
  final DateTime date;
  final FastingState state;

  /// السبب لو الحالة [FastingState.exempt].
  final FastingReason? reason;

  /// ملاحظة اختيارية كتبها المستخدم.
  final String? note;

  /// مفتاح التخزين: `yyyy-mm-dd`.
  String get key => fastingDateKey(date);

  FastingEntry copyWith({
    FastingState? state,
    FastingReason? reason,
    String? note,
    bool clearReason = false,
    bool clearNote = false,
  }) {
    return FastingEntry(
      date: date,
      state: state ?? this.state,
      reason: clearReason ? null : (reason ?? this.reason),
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'd': key,
        's': state.storageKey,
        if (reason != null) 'r': reason!.storageKey,
        if (note != null && note!.isNotEmpty) 'n': note,
      };

  /// بيرجّع `null` لو السطر تالف، بدل ما نخترع يوم مش موجود.
  static FastingEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? dateRaw = raw['d'];
    final FastingState? state = fastingStateFromKey(raw['s'] as String?);
    if (dateRaw is! String || state == null) return null;
    final DateTime? date = parseFastingDate(dateRaw);
    if (date == null) return null;
    final String? note = raw['n'] is String ? raw['n'] as String : null;
    return FastingEntry(
      date: date,
      state: state,
      reason: state == FastingState.exempt
          ? fastingReasonFromKey(raw['r'] as String?)
          : null,
      note: note,
    );
  }
}

/// بيحوّل أي تاريخ لتاريخ يوم واحد (من غير وقت).
DateTime fastingDateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// مفتاح اليوم: `2026-12-22`.
String fastingDateKey(DateTime date) {
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

/// بيقرأ مفتاح اليوم. بيرجّع `null` لو الشكل مش صح.
DateTime? parseFastingDate(String key) {
  final List<String> parts = key.split('-');
  if (parts.length != 3) return null;
  final int? year = int.tryParse(parts[0]);
  final int? month = int.tryParse(parts[1]);
  final int? day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final DateTime date = DateTime(year, month, day);
  // ٣١ فبراير مثلًا بيتحوّل لتاريخ تاني، فبنرفضه.
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}
