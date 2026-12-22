/// حساب اتجاه القبلة والمسافة للكعبة: رياضيات بحتة، بدون شبكة ولا صلاحيات.
///
/// كل الدوال هنا بتشتغل على أرقام بس، عشان تتختبر من غير موبايل ولا إنترنت.
library;

import 'dart:math' as math;

import '../../quran/quran_models.dart' show arabicNumber;

/// إحداثيات وسط الكعبة المشرفة (خط العرض، خط الطول).
const double kKaabaLatitude = 21.4225;
const double kKaabaLongitude = 39.8262;

/// أقصى دقة معقولة للبوصلة في الموبايل، بنستخدمها في التحذيرات بس.
const double kCompassWarningAccuracyDegrees = 15.0;

double _toRadians(double degrees) => degrees * math.pi / 180.0;
double _toDegrees(double radians) => radians * 180.0 / math.pi;

/// بيرجّع الزاوية في المدى من ٠ (شامل) لأقل من ٣٦٠.
double normalizeDegrees(double degrees) {
  final double wrapped = degrees % 360.0;
  return wrapped < 0 ? wrapped + 360.0 : wrapped;
}

/// اتجاه القبلة من نقطة على الأرض: الانحراف الحقيقي عن الشمال الحقيقي،
/// بالدرجات في اتجاه عقارب الساعة (٠ = شمال، ٩٠ = شرق).
///
/// المعادلة هي صيغة الانحراف الابتدائي للدائرة العظمى (initial great-circle
/// bearing) بين نقطتك والكعبة.
double qiblaBearing({required double latitude, required double longitude}) {
  final double phi1 = _toRadians(latitude);
  final double phi2 = _toRadians(kKaabaLatitude);
  final double deltaLambda = _toRadians(kKaabaLongitude - longitude);

  final double y = math.sin(deltaLambda) * math.cos(phi2);
  final double x = math.cos(phi1) * math.sin(phi2) -
      math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);

  return normalizeDegrees(_toDegrees(math.atan2(y, x)));
}

/// المسافة بالكيلومترات بين نقطتك والكعبة (صيغة هافرساين، نصف قطر أرضي ٦٣٧١ كم).
double distanceToKaabaKm({required double latitude, required double longitude}) {
  const double earthRadiusKm = 6371.0;
  final double phi1 = _toRadians(latitude);
  final double phi2 = _toRadians(kKaabaLatitude);
  final double dPhi = _toRadians(kKaabaLatitude - latitude);
  final double dLambda = _toRadians(kKaabaLongitude - longitude);

  final double a = math.sin(dPhi / 2) * math.sin(dPhi / 2) +
      math.cos(phi1) * math.cos(phi2) * math.sin(dLambda / 2) * math.sin(dLambda / 2);
  final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}

/// زاوية سهم القبلة على الشاشة: القبلة ناقص اتجاه الموبايل.
///
/// لو الموبايل متجه شمال (heading = ٠) السهم بيشاور على القبلة زي ما هي،
/// ولو الموبايل لف، السهم بيلف معاه عشان يفضل على الكعبة.
double needleDegrees({required double bearing, required double heading}) =>
    normalizeDegrees(bearing - heading);

/// زاوية قرص البوصلة: عكس اتجاه الموبايل، عشان الشمال يفضل ثابت في مكانه
/// والقرص هو اللي يلف.
double dialDegrees(double heading) => normalizeDegrees(-heading);

/// أقرب فرق دوران بين زاويتين، في المدى من -١٨٠ لـ ١٨٠.
///
/// بنستخدمه عشان السهم يلف أقصر مسافة بدل ما يلف ٣٥٠ درجة.
double shortestTurn({required double from, required double to}) {
  final double diff = normalizeDegrees(to - from);
  return diff > 180 ? diff - 360 : diff;
}

const List<String> _compassLabels = <String>[
  'شمال',
  'شمال شرق',
  'شرق',
  'جنوب شرق',
  'جنوب',
  'جنوب غرب',
  'غرب',
  'شمال غرب',
];

/// اسم أقرب اتجاه من الثمانية: «شمال شرق».
String compassLabel(double degrees) {
  final double d = normalizeDegrees(degrees);
  final int index = ((d + 22.5) ~/ 45) % 8;
  return _compassLabels[index];
}

/// الزاوية بالأرقام العربية: «١٣٦°».
String bearingLabel(double degrees) => '${arabicNumber(normalizeDegrees(degrees).round())}°';

/// بيحوّل العلامة العشرية لنقطة عربية: «٣٠٫٠٤٤٤» بدل «30.0444».
///
/// الأرقام العربية بتستخدم U+066B (٫) مش النقطة اللاتينية.
String arabicDecimalPoint(String value) => value.replaceAll('.', '\u066B');

/// المسافة بالأرقام العربية: «١٢٣٤ كم».
String distanceLabel(double km) => '${arabicNumber(km.round())} كم';

/// دقة البوصلة كدرجات تقريبية من حالة الحساس.
String accuracyLabel(double? accuracyDegrees) {
  if (accuracyDegrees == null) return 'مش معروف';
  if (accuracyDegrees <= 5) return 'دقيقة';
  if (accuracyDegrees <= kCompassWarningAccuracyDegrees) return 'مقبولة';
  return 'ضعيفة';
}
