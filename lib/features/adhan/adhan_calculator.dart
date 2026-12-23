/// حساب مواقيت الصلاة على الموبايل نفسه، من غير أي اتصال بالنت.
///
/// الأرقام هنا مش تخمين: كل طريقة حساب في التطبيق اتقارنت بأرقام Aladhan
/// لنفس اليوم ونفس الإحداثيات، ولازم تتطابق بالدقيقة. الطرق اللي التطبيق
/// بيستخدمها (٥ لمصر، ٤ للسعودية، ١ لباكستان والهند، ٢ لأمريكا وكندا،
/// ٧ لإيران، ٨ للخليج، ٩ للكويت، ١٠ لقطر، ١١ لسنغافورة، ١٢ لفرنسا،
/// ١٣ لتركيا، ١٤ لروسيا، ١٧ لماليزيا، ١٨ لتونس، ١٩ للجزائر، ٢٠ لإندونيسيا،
/// ٢١ للمغرب، ٢٢ للبرتغال، ٢٣ للأردن، و٣ الافتراضية) كلها اتطابقت.
library;

import 'package:adhan_dart/adhan_dart.dart';

import '../prayer/city_clock.dart';
import '../prayer/prayer_location.dart';

/// معاملات الحساب لطريقة Aladhan، أو null لو الطريقة مش مدعومة.
///
/// المهم هنا إننا بنبني [CalculationParameters] بأنفسنا بدل ما نستخدم
/// `CalculationMethodParameters` الجاهزة: المكتبة بتضيف فيها تعديلات على
/// الظهر والعصر والمغرب في بعض الطرق، وAladhan مش بيضيفها، فالنتيجة كانت
/// بتفرق دقيقة أو أكتر. التعديلات اللي Aladhan بيعملها فعلًا مكتوبة هنا
/// بالدقيقة، وكل واحدة منها متأكدة من رد الخادم نفسه.
CalculationParameters? adhanParametersForMethod(int methodId) {
  switch (methodId) {
    case 1:
      return _parameters(CalculationMethod.karachi, fajrAngle: 18, ishaAngle: 18);
    case 2:
      return _parameters(CalculationMethod.northAmerica, fajrAngle: 15, ishaAngle: 15);
    case 3:
      return _parameters(CalculationMethod.muslimWorldLeague, fajrAngle: 18, ishaAngle: 17);
    case 4:
      return _parameters(
        CalculationMethod.ummAlQura,
        fajrAngle: 18.5,
        ishaAngle: 0,
        ishaInterval: 90,
      );
    case 5:
      return _parameters(CalculationMethod.egyptian, fajrAngle: 19.5, ishaAngle: 17.5);
    case 7:
      return _parameters(
        CalculationMethod.tehran,
        fajrAngle: 17.7,
        ishaAngle: 14,
        maghribAngle: 4.5,
      );
    case 8:
      return _parameters(
        CalculationMethod.gulfRegion,
        fajrAngle: 19.5,
        ishaAngle: 0,
        ishaInterval: 90,
      );
    case 9:
      return _parameters(CalculationMethod.kuwait, fajrAngle: 18, ishaAngle: 17.5);
    case 10:
      return _parameters(
        CalculationMethod.qatar,
        fajrAngle: 18,
        ishaAngle: 0,
        ishaInterval: 90,
      );
    case 11:
      return _parameters(CalculationMethod.singapore, fajrAngle: 20, ishaAngle: 18);
    case 12:
      return _parameters(CalculationMethod.france, fajrAngle: 12, ishaAngle: 12);
    case 13:
      return _parameters(
        CalculationMethod.turkiye,
        fajrAngle: 18,
        ishaAngle: 17,
        adjustments: <Prayer, int>{
          Prayer.dhuhr: 5,
          Prayer.asr: 4,
          Prayer.maghrib: 7,
        },
      );
    case 14:
      return _parameters(CalculationMethod.russia, fajrAngle: 16, ishaAngle: 15);
    case 16:
      return _parameters(
        CalculationMethod.dubai,
        fajrAngle: 18.2,
        ishaAngle: 18.2,
        adjustments: <Prayer, int>{
          Prayer.dhuhr: 3,
          Prayer.maghrib: 3,
        },
      );
    case 17:
      // جاكيم ماليزيا: ٢٠/١٨. المكتبة مفيهاش طريقة باسمها، فبنستخدم «other»
      // بنفس الزوايا، والنتيجة متطابقة مع الخادم.
      return _parameters(CalculationMethod.other, fajrAngle: 20, ishaAngle: 18);
    case 18:
      return _parameters(CalculationMethod.tunisia, fajrAngle: 18, ishaAngle: 18);
    case 19:
      return _parameters(CalculationMethod.algerian, fajrAngle: 18, ishaAngle: 17);
    case 20:
      return _parameters(CalculationMethod.indonesian, fajrAngle: 20, ishaAngle: 18);
    case 21:
      return _parameters(
        CalculationMethod.morocco,
        fajrAngle: 19,
        ishaAngle: 17,
        adjustments: <Prayer, int>{
          Prayer.dhuhr: 5,
          Prayer.maghrib: 5,
        },
      );
    case 22:
      return _parameters(
        CalculationMethod.portugal,
        fajrAngle: 18,
        ishaAngle: 0,
        ishaInterval: 77,
      );
    case 23:
      return _parameters(
        CalculationMethod.jordan,
        fajrAngle: 18,
        ishaAngle: 18,
        adjustments: <Prayer, int>{Prayer.maghrib: 5},
      );
    default:
      // ٠ و٦ و١٥: مش مستخدمين في التطبيق، ومش متطابقين بالدقيقة مع الخادم،
      // فبنرجّع null ونسيب الشاشة تستخدم المواقيت المحفوظة من الخادم.
      return null;
  }
}

CalculationParameters _parameters(
  CalculationMethod method, {
  required double fajrAngle,
  required double ishaAngle,
  int ishaInterval = 0,
  double? maghribAngle,
  Map<Prayer, int>? adjustments,
}) =>
    CalculationParameters(
      method: method,
      fajrAngle: fajrAngle,
      ishaAngle: ishaAngle,
      ishaInterval: ishaInterval,
      maghribAngle: maghribAngle,
      // Aladhan الافتراضي: مذهب الشافعي للعصر.
      madhab: Madhab.shafi,
      // Aladhan الافتراضي في خطوط العرض العالية: الزاوية، مش منتصف الليل.
      // اتأكدنا من ده على لندن في يونيو: ٠٢:٣٠ فجرًا و٢٣:٢٥ عشاء، نفس الخادم.
      highLatitudeRule: HighLatitudeRule.twilightAngle,
      adjustments: adjustments,
    );

/// مواقيت الصلوات الخمس لليوم ده على الجهاز، أو null لو الطريقة مش مدعومة.
///
/// بترجّع أوقات على ساعة المدينة المختارة، مش على ساعة الموبايل: المكتبة
/// بترجّع UTC، والتحويل بيحصل هنا مرة واحدة بتوقيت المدينة. موبايل في برلين
/// والقاهرة مختارة لازم يضرب الأذان على ساعة القاهرة.
Map<String, DateTime>? calculatePrayerTimes({
  required PrayerLocation location,
  required DateTime day,
}) {
  final CalculationParameters? parameters =
      adhanParametersForMethod(location.calculationMethodId);
  if (parameters == null) return null;
  final PrayerTimes times = PrayerTimes(
    date: DateTime(day.year, day.month, day.day),
    coordinates: Coordinates(location.latitude, location.longitude),
    calculationParameters: parameters,
  );
  final String? zone = location.timeZone;
  return <String, DateTime>{
    'Fajr': inCityClock(times.fajr, zone),
    'Dhuhr': inCityClock(times.dhuhr, zone),
    'Asr': inCityClock(times.asr, zone),
    'Maghrib': inCityClock(times.maghrib, zone),
    'Isha': inCityClock(times.isha, zone),
  };
}
