/// المناسبات والأيام المعروفة في التقويم الهجري.
///
/// القايمة دي **تعريف بالتواريخ**، مش فتاوى: كل مدخل بيقول إيه اليوم ده في
/// التقويم الهجري وليه بيتذكر. الأحكام الشرعية (الصيام، الأضحية، إلخ) مكانها
/// الفقه، مش التقويم، فمش بنكتبها هنا.
library;

import 'hijri_date.dart';

/// نوع المناسبة، بيحدد لون العلامة في التقويم.
enum OccasionKind {
  /// عيد: الفطر والأضحى.
  eid,

  /// موسم أو أيام مباركة معروفة في الشهر.
  season,

  /// ذكرى تاريخية.
  history,
}

/// مناسبة هجرية: شهر ويوم (أو مدى أيام).
class IslamicOccasion {
  const IslamicOccasion({
    required this.month,
    required this.day,
    required this.title,
    required this.description,
    this.endDay,
    this.kind = OccasionKind.history,
  });

  /// الشهر الهجري (١ إلى ١٢).
  final int month;

  /// أول يوم في المناسبة.
  final int day;

  /// آخر يوم لو المناسبة مدى أيام. `null` يعني يوم واحد.
  final int? endDay;

  final String title;
  final String description;
  final OccasionKind kind;

  /// هل اليوم (شهر/يوم هجري) جوه المناسبة دي؟
  bool covers(int otherMonth, int otherDay) =>
      month == otherMonth && otherDay >= day && otherDay <= (endDay ?? day);

  /// «٢١ – ٣٠ رمضان» أو «١٠ محرم».
  String get dayLabel =>
      endDay == null ? '$day' : '$day – $endDay';
}

/// المناسبات اللي التقويم بيميّزها.
const List<IslamicOccasion> kIslamicOccasions = <IslamicOccasion>[
  IslamicOccasion(
    month: 1,
    day: 1,
    title: 'بداية السنة الهجرية',
    description: 'أول يوم في السنة الهجرية الجديدة.',
    kind: OccasionKind.season,
  ),
  IslamicOccasion(
    month: 1,
    day: 9,
    title: 'تاسوعاء',
    description: 'اليوم التاسع من محرم.',
  ),
  IslamicOccasion(
    month: 1,
    day: 10,
    title: 'عاشوراء',
    description: 'اليوم العاشر من محرم.',
    kind: OccasionKind.season,
  ),
  IslamicOccasion(
    month: 7,
    day: 27,
    title: 'الإسراء والمعراج',
    description: 'الليلة السابعة والعشرون من رجب.',
  ),
  IslamicOccasion(
    month: 9,
    day: 1,
    title: 'أول رمضان',
    description: 'أول يوم من شهر رمضان.',
    kind: OccasionKind.season,
  ),
  IslamicOccasion(
    month: 9,
    day: 17,
    title: 'غزوة بدر',
    description: 'اليوم السابع عشر من رمضان، وفيه كانت غزوة بدر.',
  ),
  IslamicOccasion(
    month: 9,
    day: 21,
    endDay: 30,
    title: 'العشر الأواخر من رمضان',
    description: 'العشر الأواخر من الشهر، وفيها بيتحرّى ليلة القدر.',
    kind: OccasionKind.season,
  ),
  IslamicOccasion(
    month: 9,
    day: 27,
    title: 'ليلة السابع والعشرين',
    description: 'الليلة السابعة والعشرون من رمضان، وهي من الليالي اللي بيتحرّى فيها ليلة القدر.',
    kind: OccasionKind.season,
  ),
  IslamicOccasion(
    month: 10,
    day: 1,
    title: 'عيد الفطر',
    description: 'أول أيام عيد الفطر.',
    kind: OccasionKind.eid,
  ),
  IslamicOccasion(
    month: 12,
    day: 1,
    endDay: 10,
    title: 'عشر ذي الحجة',
    description: 'العشر الأوائل من ذي الحجة.',
    kind: OccasionKind.season,
  ),
  IslamicOccasion(
    month: 12,
    day: 9,
    title: 'يوم عرفة',
    description: 'اليوم التاسع من ذي الحجة.',
    kind: OccasionKind.season,
  ),
  IslamicOccasion(
    month: 12,
    day: 10,
    title: 'عيد الأضحى',
    description: 'أول أيام عيد الأضحى.',
    kind: OccasionKind.eid,
  ),
  IslamicOccasion(
    month: 12,
    day: 11,
    endDay: 13,
    title: 'أيام التشريق',
    description: 'الأيام الحادي عشر والثاني عشر والثالث عشر من ذي الحجة.',
  ),
];

/// المناسبات اللي بتحصل في يوم معيّن.
List<IslamicOccasion> occasionsOn(int month, int day) => kIslamicOccasions
    .where((IslamicOccasion occasion) => occasion.covers(month, day))
    .toList(growable: false);

/// المناسبات اللي ليها يوم واحد على الأقل في الشهر ده.
List<IslamicOccasion> occasionsInMonth(int month) => kIslamicOccasions
    .where((IslamicOccasion occasion) => occasion.month == month)
    .toList(growable: false);

/// أقرب مناسبة بعد يوم معيّن، مع عدد الأيام اللي بينهم.
class NextOccasion {
  const NextOccasion({
    required this.occasion,
    required this.date,
    required this.hijri,
    required this.daysAway,
  });

  final IslamicOccasion occasion;

  /// التاريخ الميلادي لأول يوم في المناسبة.
  final DateTime date;
  final HijriDate hijri;

  /// كام يوم بين اليوم اللي اتسأل عنه وأول يوم المناسبة.
  final int daysAway;
}

/// بيدوّر على أقرب مناسبة بعد [from] (من غير اليوم نفسه).
///
/// بيمشي يوم بيوم على التقويم الحقيقي، فبيتعامل صح مع الشهور اللي ٢٩ يوم
/// ومع السنة الهجرية اللي بتلف. بترجّع `null` لو مفيش مناسبة في المدى أو لو
/// التاريخ طلع برّه مدى التقويم — بنقول للمستخدم إن مفيش، مش بنخترع مناسبة.
NextOccasion? nextOccasionAfter(HijriDate from, {int maxDays = 400}) {
  final DateTime? start = dateFromHijri(from);
  if (start == null) return null;
  for (int offset = 1; offset <= maxDays; offset++) {
    final DateTime day = DateTime(start.year, start.month, start.day + offset);
    final HijriDate? hijri = hijriFromDate(day);
    if (hijri == null) return null;
    final List<IslamicOccasion> found = occasionsOn(hijri.month, hijri.day);
    if (found.isNotEmpty) {
      return NextOccasion(
        occasion: found.first,
        date: day,
        hijri: hijri,
        daysAway: offset,
      );
    }
  }
  return null;
}
