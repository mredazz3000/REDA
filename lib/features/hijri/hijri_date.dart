/// تحويل التواريخ بين الميلادي والهجري بتقويم أم القرى.
///
/// **ليه أم القرى؟** الرئيسية بتعرض التاريخ الهجري اللي جاي من Aladhan API،
/// والـAPI بتحوّل بتقويم أم القرى (بترجّع `method: HJCoSA`). فالتقويم هنا
/// بيستخدم نفس الجدول، عشان التاريخ اللي في الرئيسية والتاريخ اللي في التقويم
/// ما يختلفوش أبدًا. الاختبارات بتقارن الناتج بتواريخ حقيقية من نفس الـAPI.
///
/// **حدود الجدول:** من ١٣٥٦ هـ لـ١٥٠٠ هـ. برّه المدى ده الدوال بترجّع `null`
/// بدل ما تخترع تاريخ.
library;

import '../../quran/quran_models.dart' show arabicNumber;
import '../prayer/prayer_models.dart' show kHijriMonths;
import '../prayer/prayer_time.dart' show hijriToArabic;
import 'ummalqura_table.dart';

/// أول يوم في الجدول (محرم ١٣٥٦ هـ) كتاريخ ميلادي.
final DateTime _epoch = DateTime.utc(1858, 11, 17);

/// رقم اليوم المعدّل لتاريخ ميلادي (زي ما الجدول مسجّل بيه).
int _mjdn(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).difference(_epoch).inDays + 1;

DateTime _dateFromMjdn(int mjdn) {
  final DateTime utc = _epoch.add(Duration(days: mjdn - 1));
  return DateTime(utc.year, utc.month, utc.day);
}

/// تاريخ هجري: سنة وشهر ويوم.
class HijriDate {
  const HijriDate({required this.year, required this.month, required this.day});

  final int year;
  final int month;
  final int day;

  /// اسم الشهر بالعربي: «رجب».
  String get monthName =>
      (month >= 1 && month <= 12) ? kHijriMonths[month - 1] : '';

  /// نفس شكل الـAPI: «13-07-1448».
  String get raw =>
      '${day.toString().padLeft(2, '0')}-${month.toString().padLeft(2, '0')}-$year';

  /// «١٣ رجب ١٤٤٨ هـ» — بنفس دالة التنسيق اللي الرئيسية بتستخدمها.
  String get arabic => hijriToArabic(raw);

  /// «رجب ١٤٤٨ هـ».
  String get monthYearArabic => '$monthName ${arabicNumber(year)} هـ';

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => 'HijriDate($year-$month-$day)';
}

/// هل السنة الهجرية دي موجودة في الجدول؟
bool isSupportedHijriYear(int year) =>
    year >= kUmmAlQuraFirstYear && year <= kUmmAlQuraLastYear;

/// عدد أيام شهر هجري (٢٩ أو ٣٠).
///
/// بترمي `RangeError` لو الشهر برّه الجدول، عشان الخطأ يبان بدل ما يطلع
/// تاريخ غلط في صمت.
int hijriMonthLength(int year, int month) {
  if (!isSupportedHijriYear(year) || month < 1 || month > 12) {
    throw RangeError('شهر هجري برّه المدى: $year-$month');
  }
  final int index = (year - kUmmAlQuraFirstYear) * 12 + (month - 1);
  return kUmmAlQuraMonthStarts[index + 1] - kUmmAlQuraMonthStarts[index];
}

/// بيحوّل تاريخ ميلادي لتاريخ هجري، أو `null` لو برّه مدى الجدول.
HijriDate? hijriFromDate(DateTime date) {
  final int mjdn = _mjdn(date);
  final List<int> starts = kUmmAlQuraMonthStarts;
  if (mjdn < starts.first || mjdn >= starts.last) return null;

  // بحث ثنائي على أول شهر بيبدأ في يوم ≤ mjdn.
  int low = 0;
  int high = starts.length - 1;
  while (low + 1 < high) {
    final int mid = (low + high) >> 1;
    if (starts[mid] <= mjdn) {
      low = mid;
    } else {
      high = mid;
    }
  }
  final int months = low;
  return HijriDate(
    year: kUmmAlQuraFirstYear + months ~/ 12,
    month: months % 12 + 1,
    day: mjdn - starts[low] + 1,
  );
}

/// بيحوّل تاريخ هجري لميلادي، أو `null` لو التاريخ برّه مدى الجدول أو مش موجود
/// (زي ٣٠ في شهر ٢٩ يوم).
DateTime? dateFromHijri(HijriDate hijri) {
  if (!isSupportedHijriYear(hijri.year)) return null;
  if (hijri.month < 1 || hijri.month > 12) return null;
  final int length = hijriMonthLength(hijri.year, hijri.month);
  if (hijri.day < 1 || hijri.day > length) return null;
  final int index = (hijri.year - kUmmAlQuraFirstYear) * 12 + (hijri.month - 1);
  return _dateFromMjdn(kUmmAlQuraMonthStarts[index] + hijri.day - 1);
}

/// ترتيب اليوم في الأسبوع على الطريقة المصرية: السبت = ٠ … الجمعة = ٦.
int egyptWeekdayIndex(DateTime date) => (date.weekday + 1) % 7;

/// اختصارات الأيام في رأس التقويم: تلات حروف، عشان كل يوم يبان لوحده.
/// (حرف واحد كان بيخلّي «السبت» و«الأحد» و«الاثنين» متشابهين.)
const List<String> kEgyptWeekdayShort = <String>[
  'سبت',
  'أحد',
  'اثن',
  'ثلا',
  'أرب',
  'خمي',
  'جمع',
];

/// أسماء الأيام كاملة بنفس الترتيب (السبت الأول).
const List<String> kEgyptWeekdayFull = <String>[
  'السبت',
  'الأحد',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
];

/// «الجمعة ١ رجب ١٤٤٨ هـ».
String formatHijriWithWeekday(HijriDate hijri, DateTime gregorian) =>
    '${kEgyptWeekdayFull[egyptWeekdayIndex(gregorian)]} ${hijri.arabic}';

/// أيام شهر هجري كاملة كتواريخ ميلادية (من ١ لآخر الشهر).
List<DateTime> hijriMonthDays(int year, int month) {
  final int length = hijriMonthLength(year, month);
  return <DateTime>[
    for (int day = 1; day <= length; day++)
      dateFromHijri(HijriDate(year: year, month: month, day: day))!,
  ];
}

/// بيحرّك الشهر الهجري خطوة لقدام أو لورا. بيرجّع `null` عند حدود الجدول.
({int year, int month})? shiftHijriMonth(int year, int month, int delta) {
  int total = (year - kUmmAlQuraFirstYear) * 12 + (month - 1) + delta;
  final int maxIndex = (kUmmAlQuraLastYear - kUmmAlQuraFirstYear + 1) * 12 - 1;
  if (total < 0 || total > maxIndex) return null;
  return (year: kUmmAlQuraFirstYear + total ~/ 12, month: total % 12 + 1);
}

/// «بعد يوم واحد» / «بعد يومين» / «بعد ١٤ يوم» / «بعد ٤٠ يوم».
String daysAwayText(int days) {
  if (days <= 0) return 'النهاردة';
  if (days == 1) return 'بعد يوم واحد';
  if (days == 2) return 'بعد يومين';
  if (days <= 10) return 'بعد ${arabicNumber(days)} أيام';
  return 'بعد ${arabicNumber(days)} يوم';
}
