import 'package:material_ui/material_ui.dart';

import '../../quran/quran_models.dart' show arabicNumber;
import 'prayer_models.dart';

/// يحوّل «11-07-1448» إلى «11 رجب 1448 هـ».
String hijriToArabic(String raw) {
  final List<String> parts = raw.split('-');
  if (parts.length != 3) return raw;
  final int day = int.tryParse(parts[0]) ?? 0;
  final int month = int.tryParse(parts[1]) ?? 0;
  final String year = parts[2];
  final String monthName = (month >= 1 && month <= 12) ? kHijriMonths[month - 1] : '';
  return '${arabicNumber(day)} $monthName ${arabicNumber(year)} هـ';
}

/// يحوّل «05:13» إلى «5:13 ص».
String to12Hour(String hhmm) {
  final List<String> parts = hhmm.split(':');
  if (parts.isEmpty) return hhmm;
  final int h = int.tryParse(parts[0]) ?? 0;
  final String m = parts.length > 1 ? parts[1] : '00';
  final String suffix = h < 12 ? 'ص' : 'م';
  int h12 = h % 12;
  if (h12 == 0) h12 = 12;
  return '${arabicNumber(h12)}:${arabicNumber(m)} $suffix';
}

/// يحوّل «05:13» إلى دقايق من بداية اليوم.
int toMinutes(String hhmm) {
  final List<String> parts = hhmm.split(':');
  if (parts.isEmpty) return 0;
  final int h = int.tryParse(parts[0]) ?? 0;
  final int m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  return h * 60 + m;
}

/// الدقايق الحالية من بداية اليوم، بالكسور.
double minutesNow() {
  final DateTime now = DateTime.now();
  return now.hour * 60 + now.minute + now.second / 60;
}

/// الصلاة الجاية: دايماً من الصلوات الخمس، والشروق مش صلاة.
@immutable
class NextPrayer {
  const NextPrayer({
    required this.key,
    required this.name,
    required this.time,
    required this.minutesLeft,
  });

  final String key;
  final String name;
  final String time;
  final int minutesLeft;
}

/// بيرجّع الصلاة الجاية بعد [nowMinutes]، أو null لو المواقيت ناقصة.
///
/// [nowMinutes] افتراضياً الوقت الحالي، وبيتبعت صريح في الاختبارات.
NextPrayer? nextPrayer(Map<String, String> timings, {double? nowMinutes}) {
  final double now = nowMinutes ?? minutesNow();
  for (final ({String key, String name}) prayer in kObligatoryPrayers) {
    final String? at = timings[prayer.key];
    if (at == null) continue;
    final int minutes = toMinutes(at);
    if (minutes > now) {
      return NextPrayer(
        key: prayer.key,
        name: prayer.name,
        time: at,
        minutesLeft: (minutes - now).round(),
      );
    }
  }
  // عدّى كل صلوات اليوم، فالجاية هي فجر بكرة.
  final String? fajr = timings['Fajr'];
  if (fajr == null) return null;
  return NextPrayer(
    key: 'Fajr',
    name: 'الفجر',
    time: fajr,
    minutesLeft: (toMinutes(fajr) + 24 * 60 - now).round(),
  );
}

/// الوقت المتبقي من غير كلمة «باقي»: «٥ ساعات و٩ دقايق».
///
/// الدقايق دايمًا بين ٠ و٥٩، ومفيش سالب.
String remainingText(int minutesLeft) {
  final int total = minutesLeft < 0 ? 0 : minutesLeft;
  final int h = total ~/ 60;
  final int m = total % 60;
  if (h == 0) return '${arabicNumber(m)} دقيقة';
  if (m == 0) return '${arabicNumber(h)} ساعة';
  return '${arabicNumber(h)} ساعة و${arabicNumber(m)} دقيقة';
}

/// «باقي ٥ ساعات و٩ دقايق».
String countdownText(int minutesLeft) => 'باقي ${remainingText(minutesLeft)}';

/// أيقونة كل وقت صلاة.
IconData prayerIcon(String key) {
  switch (key) {
    case 'Fajr':
      return Icons.nightlight_round;
    case 'Sunrise':
      return Icons.wb_twilight_rounded;
    case 'Dhuhr':
      return Icons.wb_sunny_rounded;
    case 'Asr':
      return Icons.light_mode_rounded;
    case 'Maghrib':
      return Icons.wb_twilight_rounded;
    case 'Isha':
      return Icons.dark_mode_rounded;
    default:
      return Icons.schedule_rounded;
  }
}

const List<String> _gregorianMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

const List<String> _weekdays = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

/// «الثلاثاء ٢٢ ديسمبر ٢٠٢٦».
String formatGregorianArabic(DateTime date) {
  final String day = arabicNumber(date.day);
  final String month = _gregorianMonths[date.month - 1];
  final String year = arabicNumber(date.year);
  return '${_weekdays[date.weekday - 1]} $day $month $year';
}

/// «٢٢ ديسمبر ٢٠٢٦» من غير اسم اليوم.
String formatGregorianShort(DateTime date) {
  final String day = arabicNumber(date.day);
  final String month = _gregorianMonths[date.month - 1];
  return '$day $month ${arabicNumber(date.year)}';
}
