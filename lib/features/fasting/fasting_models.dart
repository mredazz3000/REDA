/// نماذج سجل الصيام.
///
/// الحالات هنا **تسجيل** وليست حكمًا: التطبيق بيحفظ اللي المستخدم اختاره
/// بنفسه، ومش بيقول إيه المطلوب شرعًا ولا بيحكم على الأعذار. عشان كده
/// الأسماء كلها وصفية: «صمت» و«ما صمتش» و«ما صمتش لسبب».
///
/// **شكل التخزين** متفق عليه مع طبقة المزامنة: يوم واحد لكل مفتاح، ومفتاح
/// تاريخ بصيغة `yyyy-MM-dd` بتقويم الجهاز المحلي، وقيمة قصيرة للحالة، وختم
/// وقت لكل تعديل. الحالات: `fasted` و`missed` و`exempt` و`cleared`.
library;

/// حالة اليوم الواحد في السجل.
enum FastingState {
  /// المستخدم سجّل إنه صام اليوم ده.
  fasted,

  /// المستخدم سجّل إنه ما صامش، من غير سبب.
  missed,

  /// المستخدم سجّل إنه ما صامش، واختار السبب اللي يناسبه من القايمة.
  exempt,

  /// اليوم اتسجّل قبل كده وبعدين المستخدم مسح تسجيله.
  ///
  /// مش بنشيل المفتاح من التخزين عشان المزامنة ما تعتبرهوش يوم ضايع؛ بنكتب
  /// الحالة `cleared` وبنزوّد ختم الوقت زي أي تعديل تاني.
  cleared,
}

extension FastingStateText on FastingState {
  /// الوصف الكامل: «صمت» / «ما صمتش» / «ما صمتش لسبب» / «مش مسجل».
  String get label {
    switch (this) {
      case FastingState.fasted:
        return 'صمت';
      case FastingState.missed:
        return 'ما صمتش';
      case FastingState.exempt:
        return 'ما صمتش لسبب';
      case FastingState.cleared:
        return 'مش مسجل';
    }
  }

  /// وصف قصير للمفتاح (legend) والشبكة.
  String get shortLabel {
    switch (this) {
      case FastingState.fasted:
        return 'صمت';
      case FastingState.missed:
        return 'ما صمتش';
      case FastingState.exempt:
        return 'بسبب';
      case FastingState.cleared:
        return 'مش مسجل';
    }
  }

  /// القيمة اللي بتتحفظ في التخزين المحلي وفي المزامنة.
  String get storageKey => name;

  /// هل الحالة دي تسجيل فعلي؟ `cleared` معناها إن اليوم مش مسجل.
  bool get isRecorded => this != FastingState.cleared;
}

/// بيقرأ حالة محفوظة. بيرجّع `null` لو القيمة مش معروفة.
FastingState? fastingStateFromKey(String? key) {
  if (key == null) return null;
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

/// بيقرأ سبب محفوظ. بيرجّع `null` لو القيمة مش معروفة.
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
    required this.editedAt,
    this.reason,
    this.note,
  });

  /// التاريخ من غير وقت (السنة والشهر واليوم بس).
  final DateTime date;
  final FastingState state;

  /// وقت آخر تعديل على اليوم ده. بيتحدّث مع كل كتابة، عشان المزامنة تعرف
  /// أي نسخة أحدث لما جهازين يختلفوا على نفس اليوم.
  final DateTime editedAt;

  /// السبب لو الحالة [FastingState.exempt].
  final FastingReason? reason;

  /// ملاحظة اختيارية كتبها المستخدم (محلية بس).
  final String? note;

  /// مفتاح التخزين: `yyyy-MM-dd`.
  String get key => fastingDateKey(date);

  /// هل اليوم ده متسجل فعلاً؟ `cleared` مش تسجيل.
  bool get isRecorded => state.isRecorded;

  Map<String, Object?> toJson() => <String, Object?>{
        'date': key,
        'state': state.storageKey,
        'reason': reason?.storageKey,
        'note': note,
        'editedAt': editedAt.millisecondsSinceEpoch,
      };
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
