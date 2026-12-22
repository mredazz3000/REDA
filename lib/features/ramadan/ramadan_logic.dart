/// حساب حالة رمضان: قبل الشهر، جواه، أو بعده.
///
/// كل الحساب مبني على نفس التحويل الهجري اللي التقويم والرئيسية بيستخدموه
/// (`hijriFromDate`)، فمفيش مصدر تاني للتواريخ.
library;

import '../../quran/quran_models.dart' show arabicNumber;
import '../hijri/hijri_date.dart';
import '../prayer/prayer_time.dart' show to12Hour;

/// فين إحنا بالنسبة لرمضان.
enum RamadanPhase {
  /// الشهر لسه ما جاش.
  before,

  /// إحنا جوه رمضان.
  during,

  /// رمضان خلص، والمستنى اللي جاي.
  after,
}

/// حالة رمضان النهاردة.
class RamadanStatus {
  const RamadanStatus({
    required this.phase,
    required this.today,
    required this.hijri,
    required this.ramadanStart,
    required this.ramadanEnd,
    required this.ramadanLength,
    this.dayOfRamadan,
    this.daysLeftInRamadan,
    this.daysUntilRamadan,
    this.nextRamadanStart,
    this.daysUntilNextRamadan,
  });

  final RamadanPhase phase;
  final DateTime today;
  final HijriDate hijri;

  /// أول يوم رمضان اللي بنتكلم عنه (اللي جاي، أو الحالي، أو اللي فات).
  final DateTime ramadanStart;

  /// آخر يوم في رمضان ده.
  final DateTime ramadanEnd;

  /// عدد أيام الشهر (٢٩ أو ٣٠).
  final int ramadanLength;

  /// رقم اليوم في رمضان (١ إلى ٣٠)، لو إحنا جواه.
  final int? dayOfRamadan;

  /// كام يوم فاضل بعد النهاردة، لو إحنا جواه.
  final int? daysLeftInRamadan;

  /// كام يوم فاضل على رمضان، لو إحنا قبله.
  final int? daysUntilRamadan;

  /// أول يوم في رمضان اللي جاي، لو إحنا بعده.
  final DateTime? nextRamadanStart;

  /// كام يوم فاضل على رمضان اللي جاي، لو إحنا بعده.
  final int? daysUntilNextRamadan;

  /// هل النهاردة من العشر الأواخر؟
  bool get isLastTenNights =>
      phase == RamadanPhase.during &&
      dayOfRamadan != null &&
      dayOfRamadan! >= 21;

  /// هل الليلة وترية (٢١، ٢٣، ٢٥، ٢٧، ٢٩)؟
  bool get isOddNight =>
      phase == RamadanPhase.during && dayOfRamadan != null && dayOfRamadan!.isOdd;

  /// هل رمضان بعيد؟ بنقولها بصراحة بدل ما نعرض عدّاد لشهر مش جاي.
  bool get isFar => phase != RamadanPhase.during && (daysUntilRamadan ?? daysUntilNextRamadan ?? 0) > 60;
}

/// حالة رمضان بالنسبة لتاريخ معيّن. بترجّع `null` لو التاريخ برّه مدى التقويم.
RamadanStatus? ramadanStatus(DateTime today) {
  final DateTime day = DateTime(today.year, today.month, today.day);
  final HijriDate? hijri = hijriFromDate(day);
  if (hijri == null) return null;

  if (hijri.month == 9) {
    final int length = hijriMonthLength(hijri.year, 9);
    return RamadanStatus(
      phase: RamadanPhase.during,
      today: day,
      hijri: hijri,
      ramadanStart: dateFromHijri(HijriDate(year: hijri.year, month: 9, day: 1))!,
      ramadanEnd: dateFromHijri(HijriDate(year: hijri.year, month: 9, day: length))!,
      ramadanLength: length,
      dayOfRamadan: hijri.day,
      daysLeftInRamadan: length - hijri.day,
    );
  }

  if (hijri.month < 9) {
    final DateTime start =
        dateFromHijri(HijriDate(year: hijri.year, month: 9, day: 1))!;
    final int length = hijriMonthLength(hijri.year, 9);
    return RamadanStatus(
      phase: RamadanPhase.before,
      today: day,
      hijri: hijri,
      ramadanStart: start,
      ramadanEnd:
          dateFromHijri(HijriDate(year: hijri.year, month: 9, day: length))!,
      ramadanLength: length,
      daysUntilRamadan: start.difference(day).inDays,
    );
  }

  // بعد رمضان: بنحسب رمضان اللي فات ورمضان اللي جاي.
  final DateTime pastStart =
      dateFromHijri(HijriDate(year: hijri.year, month: 9, day: 1))!;
  final int pastLength = hijriMonthLength(hijri.year, 9);
  final DateTime? nextStart =
      dateFromHijri(HijriDate(year: hijri.year + 1, month: 9, day: 1));
  return RamadanStatus(
    phase: RamadanPhase.after,
    today: day,
    hijri: hijri,
    ramadanStart: pastStart,
    ramadanEnd:
        dateFromHijri(HijriDate(year: hijri.year, month: 9, day: pastLength))!,
    ramadanLength: pastLength,
    nextRamadanStart: nextStart,
    daysUntilNextRamadan: nextStart?.difference(day).inDays,
  );
}

/// أوقات الصيام النهاردة: آخر وقت السحور (الفجر) ووقت الإفطار (المغرب).
///
/// بترجّع `null` لو المواقيت مش متاحة، عشان الشاشة تقول الحقيقة بدل ما تخترع وقت.
({String suhoorEnds, String iftar})? fastingTimes(Map<String, String> timings) {
  final String? fajr = timings['Fajr'];
  final String? maghrib = timings['Maghrib'];
  if (fajr == null || maghrib == null) return null;
  return (suhoorEnds: to12Hour(fajr), iftar: to12Hour(maghrib));
}

/// عدّاد بسيط: «باقي ٢٥ يوم» / «باقي يوم واحد» / «النهاردة».
String daysLeftText(int days) {
  if (days <= 0) return 'النهاردة';
  if (days == 1) return 'باقي يوم واحد';
  if (days == 2) return 'باقي يومين';
  if (days <= 10) return 'باقي ${arabicNumber(days)} أيام';
  return 'باقي ${arabicNumber(days)} يوم';
}
