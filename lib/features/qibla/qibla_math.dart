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

/// هامش الاتجاه اللي بنعتبره «متجه على القبلة»: ٣ درجات يمين أو شمال.
/// أقل من كده مش فرق يبان في إيد ماسكة موبايل.
const double kAlignedToleranceDegrees = 3.0;

/// الهامش اللي بنخرج بيه من حالة «متجه على القبلة»: ٦ درجات.
/// أكبر من هامش الدخول عشان الحالة ما ترفرفش مع اهتزاز بسيط في القراءة.
const double kAlignedReleaseDegrees = 6.0;

/// معامل التنعيم الافتراضي لاتجاه البوصلة: كل قراءة جديدة بتحرّك السهم
/// ربع المسافة ناحية القراءة، فالسهم بيمشي بسلاسة بدل ما يترعش.
const double kHeadingSmoothingFactor = 0.25;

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
double qiblaBearing({required double latitude, required double longitude}) =>
    bearingBetween(
      fromLatitude: latitude,
      fromLongitude: longitude,
      toLatitude: kKaabaLatitude,
      toLongitude: kKaabaLongitude,
    );

/// اتجاه نقطة من نقطة تانية على الأرض: الانحراف الحقيقي عن الشمال الحقيقي،
/// بالدرجات في اتجاه عقارب الساعة (٠ = شمال، ٩٠ = شرق).
///
/// نفس معادلة القبلة بالظبط، بس لأي نقطتين. المساجد القريبة بتستخدمها عشان
/// تقول اتجاه كل مسجد من مكان المستخدم.
double bearingBetween({
  required double fromLatitude,
  required double fromLongitude,
  required double toLatitude,
  required double toLongitude,
}) {
  final double phi1 = _toRadians(fromLatitude);
  final double phi2 = _toRadians(toLatitude);
  final double deltaLambda = _toRadians(toLongitude - fromLongitude);

  final double y = math.sin(deltaLambda) * math.cos(phi2);
  final double x = math.cos(phi1) * math.sin(phi2) -
      math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);

  return normalizeDegrees(_toDegrees(math.atan2(y, x)));
}

/// المسافة بالكيلومترات بين نقطتك والكعبة (صيغة هافرساين، نصف قطر أرضي ٦٣٧١ كم).
double distanceToKaabaKm({required double latitude, required double longitude}) =>
    distanceKmBetween(
      fromLatitude: latitude,
      fromLongitude: longitude,
      toLatitude: kKaabaLatitude,
      toLongitude: kKaabaLongitude,
    );

/// المسافة بالكيلومترات بين نقطتين على سطح الأرض (صيغة هافرساين، نصف قطر ٦٣٧١ كم).
double distanceKmBetween({
  required double fromLatitude,
  required double fromLongitude,
  required double toLatitude,
  required double toLongitude,
}) {
  const double earthRadiusKm = 6371.0;
  final double phi1 = _toRadians(fromLatitude);
  final double phi2 = _toRadians(toLatitude);
  final double dPhi = _toRadians(toLatitude - fromLatitude);
  final double dLambda = _toRadians(toLongitude - fromLongitude);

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

/// تنعيم اتجاه الموبايل: متوسط متحرك دائري بين القراءة القديمة والجديدة.
///
/// حساس البوصلة بيبعت قراءة كل شوية بفرق درجة أو درجتين، ولو حرّكنا السهم
/// على القراءة الخام هيترعش في إيد المستخدم. التنعيم بيمشي على أقصر قوس
/// (مش على الفرق الحسابي) عشان عند ٠/٣٦٠ درجة ما يلفش نص لفة غلط.
double smoothHeading({
  required double? previous,
  required double next,
  double factor = kHeadingSmoothingFactor,
}) {
  final double clamped = factor.clamp(0.0, 1.0);
  if (previous == null) return normalizeDegrees(next);
  return normalizeDegrees(previous + shortestTurn(from: previous, to: next) * clamped);
}

/// هل السهم قريب كفاية من العلامة اللي فوق القرص (٠ درجة)؟
bool isQiblaAligned(
  double needleDegreesValue, {
  double tolerance = kAlignedToleranceDegrees,
}) =>
    shortestTurn(from: 0, to: needleDegreesValue).abs() <= tolerance;

/// عدد الدرجات اللي لسه محتاج تلفها، مقرّبة لأقرب ٥ درجات، ومعاها ناحية اللف.
///
/// موجب = يمين (عقارب الساعة)، سالب = يسار.
double turnDegrees(double needleDegreesValue) {
  final double turn = shortestTurn(from: 0, to: needleDegreesValue);
  return (turn / 5).roundToDouble() * 5;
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
