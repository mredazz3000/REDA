/// بناء قائمة الأذانات الجاية: منطق بحت بيتختبر من غير موبايل.
library;

import '../fajr/fajr_alarm.dart' show parseHhmm;
import '../prayer/city_clock.dart';
import '../prayer/prayer_location.dart';
import '../prayer/prayer_models.dart' show kObligatoryPrayers;
import 'adhan_calculator.dart';
import 'adhan_models.dart';

/// كام يوم بنسجّلهم قدام. أسبوعين معناها إن الموبايل يقدر يفضل مقفول
/// أسبوعين من غير ما الأذان يقف، من غير أي اتصال بالنت.
const int kAdhanScheduleDays = 14;

/// بيرجّع مواقيت اليوم من مُحلّل، أو null لو مش عارف يحسبه.
typedef DayTimesResolver = Map<String, DateTime>? Function(DateTime day);

/// بيحوّل مواقيت «HH:mm» الجاهزة من الخادم لأوقات حقيقية في اليوم ده.
///
/// الـ«HH:mm» ده ساعة حيطة المدينة المختارة، فبيتبني على ساعة المدينة نفسها
/// ([timeZone])، مش على ساعة الموبايل.
Map<String, DateTime>? hhmmToDateTimes(
  Map<String, String> timings,
  DateTime day, {
  String? timeZone,
}) {
  final Map<String, DateTime> result = <String, DateTime>{};
  for (final ({String key, String name}) prayer in kObligatoryPrayers) {
    final ({int hour, int minute})? parsed = parseHhmm(timings[prayer.key]);
    if (parsed == null) return null;
    result[prayer.key] = cityWallClock(
      timeZone,
      year: day.year,
      month: day.month,
      day: day.day,
      hour: parsed.hour,
      minute: parsed.minute,
    );
  }
  return result;
}

/// كل الأذانات الجاية من [now]، مرتبة بالوقت.
///
/// بيسيب اللي فات، وبيوقف عند أول يوم مش عارف يحسبه (من غير ما يخترع وقت).
List<AdhanSlot> buildAdhanSlots({
  required DateTime now,
  required DayTimesResolver dayTimes,
  int days = kAdhanScheduleDays,
  DateTime? firstDay,
}) {
  // أول يوم في القايمة هو يوم المدينة المختارة. من غير [firstDay] بنستخدم يوم
  // الموبايل، وده اللي بيتحصل لما مفيش مدينة مختارة أصلًا.
  final DateTime start = firstDay ?? DateTime(now.year, now.month, now.day);
  final List<AdhanSlot> slots = <AdhanSlot>[];
  for (int i = 0; i < days; i++) {
    final DateTime day = DateTime(start.year, start.month, start.day + i);
    final Map<String, DateTime>? times = dayTimes(day);
    if (times == null) continue;
    for (final ({String key, String name}) prayer in kObligatoryPrayers) {
      final DateTime? at = times[prayer.key];
      if (at == null || !at.isAfter(now)) continue;
      slots.add(AdhanSlot(prayer: prayer.key, name: prayer.name, at: at));
    }
  }
  slots.sort((AdhanSlot a, AdhanSlot b) => a.at.compareTo(b.at));
  return slots;
}

/// مصدر المواقيت اللي الأذان بيستخدمه.
///
/// الأساس: حساب على الموبايل من [location]، فمفيش أي اعتماد على النت.
/// الاحتياطي: آخر مواقيت جاية من الخادم، وبتتستخدم بس للطرق اللي الحساب
/// مش بيدعمها، وبس في نفس اليوم اللي اتجابت فيه.
class AdhanScheduleSource {
  const AdhanScheduleSource({
    required this.location,
    this.cachedTimings,
    this.cachedDay,
  });

  final PrayerLocation location;
  final Map<String, String>? cachedTimings;
  final DateTime? cachedDay;

  Map<String, DateTime>? timesFor(DateTime day) {
    final Map<String, DateTime>? calculated =
        calculatePrayerTimes(location: location, day: day);
    if (calculated != null) return calculated;
    final Map<String, String>? cached = cachedTimings;
    final DateTime? cachedAt = cachedDay;
    if (cached == null || cachedAt == null) return null;
    // «نفس اليوم» هنا معناه نفس اليوم في المدينة المختارة، لأن المواقيت
    // المحفوظة جاية من الخادم بتوقيت المدينة.
    final DateTime cachedDayThere = cityToday(location.timeZone, cachedAt);
    final bool sameDay = cachedDayThere.year == day.year &&
        cachedDayThere.month == day.month &&
        cachedDayThere.day == day.day;
    if (!sameDay) return null;
    return hhmmToDateTimes(cached, day, timeZone: location.timeZone);
  }

  /// كل الأذانات الجاية من [now].
  List<AdhanSlot> slotsFrom(DateTime now, {int days = kAdhanScheduleDays}) =>
      buildAdhanSlots(
        now: now,
        dayTimes: timesFor,
        days: days,
        firstDay: cityToday(location.timeZone, now),
      );
}
