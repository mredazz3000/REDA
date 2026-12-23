import 'dart:math' as math;

/// A prayer-time location chosen by the user or resolved from the Qibla location path.
class PrayerLocation {
  const PrayerLocation({
    required this.cityId,
    required this.cityName,
    required this.countryCode,
    required this.countryName,
    required this.latitude,
    required this.longitude,
    this.timeZone,
    this.followsDevice = false,
  });

  /// The first-launch location is explicit in Settings and on prayer screens.
  static const PrayerLocation cairo = PrayerLocation(
    cityId: '360630',
    cityName: 'القاهرة',
    countryCode: 'EG',
    countryName: 'مصر',
    latitude: 30.06263,
    longitude: 31.24967,
    timeZone: 'Africa/Cairo',
  );

  final String? cityId;
  final String cityName;
  final String countryCode;
  final String countryName;
  final double latitude;
  final double longitude;

  /// The selected city's IANA time zone, such as `Europe/Berlin`.
  ///
  /// The screen shows that city's wall-clock times, so the alarm has to ring
  /// at those hours in that zone. Null only on a location saved before the
  /// zone was stored: then the old device-local behaviour is kept until the
  /// city is picked again or resolved from the device.
  final String? timeZone;

  /// If true, the saved coordinates are refreshed from the device on app load.
  final bool followsDevice;

  String get selectionKey => followsDevice ? 'device' : 'city:${cityId ?? cacheKey}';

  /// Caches are keyed by city, whether chosen from the list or resolved from
  /// the device. Fine-grained device coordinates are used only when no nearby
  /// catalogue city can identify the location.
  String get cacheKey {
    if (cityId != null) return 'city:$cityId';
    return '${followsDevice ? 'device' : 'city'}:$_coordinateBucket';
  }

  String get displayName {
    if (followsDevice) {
      return cityName.isEmpty || cityName == 'موقعك الحالي'
          ? 'موقعك الحالي'
          : 'موقعك الحالي · قرب $cityName';
    }
    return countryName.isEmpty ? cityName : '$cityName · $countryName';
  }

  int get calculationMethodId => calculationMethodForCountry(countryCode).id;

  String get calculationMethodName => calculationMethodForCountry(countryCode).name;

  String get _coordinateBucket =>
      '${latitude.toStringAsFixed(2)}:${longitude.toStringAsFixed(2)}';

  Map<String, Object?> toJson() => <String, Object?>{
        'cityId': cityId,
        'cityName': cityName,
        'countryCode': countryCode,
        'countryName': countryName,
        'latitude': latitude,
        'longitude': longitude,
        'timeZone': timeZone,
        'followsDevice': followsDevice,
      };

  factory PrayerLocation.fromJson(Map<String, dynamic> json) {
    final Object? latitude = json['latitude'];
    final Object? longitude = json['longitude'];
    final Object? cityId = json['cityId'];
    if (latitude is! num || longitude is! num) return cairo;
    return PrayerLocation(
      cityId: cityId is String ? cityId : null,
      cityName: json['cityName'] is String ? json['cityName'] as String : 'القاهرة',
      countryCode: json['countryCode'] is String ? json['countryCode'] as String : 'EG',
      countryName: json['countryName'] is String ? json['countryName'] as String : 'مصر',
      timeZone: json['timeZone'] is String ? json['timeZone'] as String : null,
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      followsDevice: json['followsDevice'] == true,
    );
  }

  factory PrayerLocation.fromCity({
    required String id,
    required String cityName,
    required String countryCode,
    required String countryName,
    required double latitude,
    required double longitude,
    String? timeZone,
  }) =>
      PrayerLocation(
        cityId: id,
        cityName: cityName,
        countryCode: countryCode,
        countryName: countryName,
        latitude: latitude,
        longitude: longitude,
        timeZone: timeZone,
      );

  factory PrayerLocation.fromDevice({
    required String? cityId,
    required String cityName,
    required String countryCode,
    required String countryName,
    required double latitude,
    required double longitude,
    String? timeZone,
  }) =>
      PrayerLocation(
        cityId: cityId,
        cityName: cityName,
        countryCode: countryCode,
        countryName: countryName,
        latitude: latitude,
        longitude: longitude,
        timeZone: timeZone,
        followsDevice: true,
      );

  PrayerLocation copyWith({
    String? cityId,
    String? cityName,
    String? countryCode,
    String? countryName,
    double? latitude,
    double? longitude,
    String? timeZone,
    bool? followsDevice,
  }) =>
      PrayerLocation(
        cityId: cityId ?? this.cityId,
        cityName: cityName ?? this.cityName,
        countryCode: countryCode ?? this.countryCode,
        countryName: countryName ?? this.countryName,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        timeZone: timeZone ?? this.timeZone,
        followsDevice: followsDevice ?? this.followsDevice,
      );

  double distanceKmTo(double latitude, double longitude) {
    const double radiusKm = 6371.0;
    final double lat1 = _radians(this.latitude);
    final double lat2 = _radians(latitude);
    final double dLat = lat2 - lat1;
    final double dLon = _radians(longitude - this.longitude);
    final double a = math.pow(math.sin(dLat / 2), 2).toDouble() +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2).toDouble();
    return radiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
}

class PrayerCalculationMethod {
  const PrayerCalculationMethod(this.id, this.name);

  final int id;
  final String name;
}

/// Uses the locally applicable Aladhan method where there is a national method.
/// Countries without a clear local mapping use the widely used MWL method (3).
PrayerCalculationMethod calculationMethodForCountry(String countryCode) {
  switch (countryCode.toUpperCase()) {
    case 'EG':
      return const PrayerCalculationMethod(5, 'الهيئة المصرية العامة للمساحة');
    case 'SA':
      return const PrayerCalculationMethod(4, 'أم القرى');
    case 'PK':
    case 'IN':
    case 'BD':
    case 'AF':
      return const PrayerCalculationMethod(1, 'جامعة العلوم الإسلامية، كراتشي');
    case 'US':
    case 'CA':
      return const PrayerCalculationMethod(2, 'الجمعية الإسلامية لأمريكا الشمالية');
    case 'IR':
      return const PrayerCalculationMethod(7, 'معهد الجيوفيزياء، جامعة طهران');
    case 'KW':
      return const PrayerCalculationMethod(9, 'الكويت');
    case 'QA':
      return const PrayerCalculationMethod(10, 'قطر');
    case 'AE':
    case 'BH':
    case 'OM':
    case 'YE':
      return const PrayerCalculationMethod(8, 'طريقة الخليج');
    case 'SG':
      return const PrayerCalculationMethod(11, 'مجلس الشؤون الإسلامية في سنغافورة');
    case 'FR':
      return const PrayerCalculationMethod(12, 'اتحاد المنظمات الإسلامية في فرنسا');
    case 'TR':
      return const PrayerCalculationMethod(13, 'رئاسة الشؤون الدينية التركية');
    case 'RU':
      return const PrayerCalculationMethod(14, 'الإدارة الدينية لمسلمي روسيا');
    case 'MY':
      return const PrayerCalculationMethod(17, 'جاكيم، ماليزيا');
    case 'TN':
      return const PrayerCalculationMethod(18, 'تونس');
    case 'DZ':
      return const PrayerCalculationMethod(19, 'الجزائر');
    case 'ID':
      return const PrayerCalculationMethod(20, 'وزارة الشؤون الدينية، إندونيسيا');
    case 'MA':
      return const PrayerCalculationMethod(21, 'المغرب');
    case 'PT':
      return const PrayerCalculationMethod(22, 'الجماعة الإسلامية في لشبونة');
    case 'JO':
      return const PrayerCalculationMethod(23, 'وزارة الأوقاف الأردنية');
    default:
      return const PrayerCalculationMethod(3, 'رابطة العالم الإسلامي');
  }
}

const Map<String, String> kArabicCountryNames = <String, String>{
  'AE': 'الإمارات',
  'AF': 'أفغانستان',
  'BH': 'البحرين',
  'BD': 'بنغلاديش',
  'CA': 'كندا',
  'DZ': 'الجزائر',
  'EG': 'مصر',
  'FR': 'فرنسا',
  'ID': 'إندونيسيا',
  'IN': 'الهند',
  'IR': 'إيران',
  'JO': 'الأردن',
  'KW': 'الكويت',
  'MA': 'المغرب',
  'MY': 'ماليزيا',
  'OM': 'عُمان',
  'PK': 'باكستان',
  'PT': 'البرتغال',
  'QA': 'قطر',
  'RU': 'روسيا',
  'SA': 'السعودية',
  'SG': 'سنغافورة',
  'TN': 'تونس',
  'TR': 'تركيا',
  'US': 'الولايات المتحدة',
  'YE': 'اليمن',
};

String localizedCountryName(String code, String fallback) =>
    kArabicCountryNames[code.toUpperCase()] ?? fallback;
