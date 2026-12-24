/// ساعة المدينة المختارة: التحويل الوحيد بين لحظة حقيقية وساعة حيطة المدينة.
///
/// الشاشة بتعرض مواقيت المدينة زي ما هي في توقيت المدينة نفسه. عشان المنبّه
/// ما يختلفش معاها أبدًا، كل وقت بيتحوّل هنا بتوقيت المدينة، مش بتوقيت
/// الموبايل. اللي بيتحسب من غير توقيت مدينة (زي الأجهزة اللي لسه ما اختارتش
/// مدينة) بيرجع لسلوك الموبايل القديم.
library;

import 'package:flutter/foundation.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _ready = false;

/// أسماء التوقيتات اللي فشل تحويلها.
///
/// لازم تفضل فاضية. أي اسم هنا معناه إن المدينة دي رجعت لساعة الموبايل، وده
/// الغلط الأصلي اللي الملف ده موجود عشان يمنعه — فبنخلي الفشل ظاهر بدل ما
/// يعدي في هدوء.
final Set<String> unresolvedCityZones = <String>{};

/// تحميل قاعدة التوقيتات مرة واحدة، عند أول حاجة ليها.
///
/// بنحمّل `latest_all` مش `latest`: من timezone 0.10.1 مجموعة `latest` مختصرة
/// (419 توقيت)، وكتالوج المدن بتاعنا (GeoNames) فيه ٣٥٦ اسم، منهم ١٥ مش موجودين
/// في المختصرة — زي Europe/Saratov و Asia/Yangon. `getLocation` بيرمي عليهم،
/// والمدينة كانت بترجع لساعة الموبايل من غير ما حد ياخد باله.
void ensureTimeZonesLoaded() {
  if (_ready) return;
  tzdata.initializeTimeZones();
  _ready = true;
}

/// توقيت المدينة، أو null لو الاسم مش معروف أو مفيش مدينة.
tz.Location? cityClock(String? timeZone) {
  if (timeZone == null || timeZone.isEmpty) return null;
  ensureTimeZonesLoaded();
  try {
    return tz.getLocation(timeZone);
  } catch (error) {
    unresolvedCityZones.add(timeZone);
    assert(() {
      debugPrint('city_clock: توقيت مش معروف "$timeZone" — رجعنا لساعة الموبايل');
      debugPrint('$error');
      return true;
    }());
    return null;
  }
}

/// نفس اللحظة، معروضة على ساعة المدينة.
DateTime inCityClock(DateTime instant, String? timeZone) {
  final tz.Location? clock = cityClock(timeZone);
  return clock == null ? instant.toLocal() : tz.TZDateTime.from(instant, clock);
}

/// تاريخ اليوم في المدينة المختارة، من غير ساعة: سنة وشهر ويوم بس.
///
/// الحساب بيبدأ من «يوم» المدينة، مش من يوم الموبايل: موبايل في برلين الساعة
/// ٢٣:٣٠ يوم ٢٢، القاهرة فيها ٠٠:٣٠ يوم ٢٣، فالفجر اللي بيتحسب هو فجر ٢٣.
DateTime cityToday(String? timeZone, DateTime now) {
  final DateTime there = inCityClock(now, timeZone);
  return DateTime(there.year, there.month, there.day);
}

/// ساعة حيطة المدينة → اللحظة الحقيقية اللي بتقابلها.
DateTime cityWallClock(
  String? timeZone, {
  required int year,
  required int month,
  required int day,
  required int hour,
  required int minute,
}) {
  final tz.Location? clock = cityClock(timeZone);
  if (clock == null) return DateTime(year, month, day, hour, minute);
  return tz.TZDateTime(clock, year, month, day, hour, minute);
}
