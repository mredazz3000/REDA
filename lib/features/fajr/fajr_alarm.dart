/// حساب وقت منبه الفجر: منطق بحت بيتختبر من غير موبايل.
library;

import '../../quran/quran_models.dart' show arabicNumber;
import '../prayer/prayer_time.dart' show formatGregorianShort, to12Hour;

/// بيقرا «05:14» ويرجّع ساعة ودقيقة، أو null لو النص مش وقت صالح.
({int hour, int minute})? parseHhmm(String? hhmm) {
  if (hhmm == null) return null;
  final List<String> parts = hhmm.split(':');
  if (parts.length < 2) return null;
  final int? hour = int.tryParse(parts[0]);
  final int? minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return (hour: hour, minute: minute);
}

/// أول مرة هيضرب فيها منبه الفجر بعد [now].
///
/// لو وقت الفجر لسه جاي النهاردة، بيرجّع النهاردة؛ لو عدّى، بيرجّع بكرة.
DateTime? nextFajrAt(String? hhmm, DateTime now) {
  final ({int hour, int minute})? parsed = parseHhmm(hhmm);
  if (parsed == null) return null;
  DateTime candidate = DateTime(now.year, now.month, now.day, parsed.hour, parsed.minute);
  if (!candidate.isAfter(now)) {
    candidate = candidate.add(const Duration(days: 1));
  }
  return candidate;
}

/// «النهاردة ٥:١٤ ص» أو «بكرة ٥:١٤ ص».
String alarmMomentLabel(DateTime moment, DateTime now) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime day = DateTime(moment.year, moment.month, moment.day);
  final int diff = day.difference(today).inDays;
  final String time = to12Hour(
    '${moment.hour.toString().padLeft(2, '0')}:${moment.minute.toString().padLeft(2, '0')}',
  );
  if (diff == 0) return 'النهاردة $time';
  if (diff == 1) return 'بكرة $time';
  return '${formatGregorianShort(moment)} $time';
}

/// وقت الفجر بصيغة العرض: «٥:١٤ ص».
String fajrTimeLabel(String? hhmm) {
  final ({int hour, int minute})? parsed = parseHhmm(hhmm);
  if (parsed == null) return 'مش معروف';
  return to12Hour('${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}');
}

/// باقي كام على المنبه: «باقي ٧ ساعات و٣ دقايق».
String untilAlarmLabel(DateTime moment, DateTime now) {
  final Duration left = moment.difference(now);
  final int total = left.isNegative ? 0 : left.inMinutes;
  final int hours = total ~/ 60;
  final int minutes = total % 60;
  if (hours == 0) return 'باقي ${arabicNumber(minutes)} دقيقة';
  if (minutes == 0) return 'باقي ${arabicNumber(hours)} ساعة';
  return 'باقي ${arabicNumber(hours)} ساعة و${arabicNumber(minutes)} دقيقة';
}
