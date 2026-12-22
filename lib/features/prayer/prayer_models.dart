/// Prayer-time results and prayer names.
library;

import 'prayer_location.dart';

class PrayerTimes {
  const PrayerTimes({
    required this.timings,
    required this.hijri,
    required this.city,
    this.countryCode = 'EG',
    this.latitude = 30.06263,
    this.longitude = 31.24967,
    this.locationKey = 'city:360630',
    this.methodId = 5,
    this.followsDevice = false,
  });

  /// Keys are Fajr, Sunrise, Dhuhr, Asr, Maghrib, and Isha; values use HH:mm.
  final Map<String, String> timings;
  final String hijri;

  /// The exact location label used for this result, persisted with the cache.
  final String city;
  final String countryCode;
  final double latitude;
  final double longitude;
  final String locationKey;
  final int methodId;
  final bool followsDevice;

  String get methodName => calculationMethodForCountry(countryCode).name;

  PrayerTimes relabeledFor(PrayerLocation location) => PrayerTimes(
        timings: timings,
        hijri: hijri,
        city: location.displayName,
        countryCode: location.countryCode,
        latitude: latitude,
        longitude: longitude,
        locationKey: location.cacheKey,
        methodId: methodId,
        followsDevice: location.followsDevice,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'timings': timings,
        'hijri': hijri,
        'city': city,
        'countryCode': countryCode,
        'latitude': latitude,
        'longitude': longitude,
        'locationKey': locationKey,
        'methodId': methodId,
        'followsDevice': followsDevice,
      };

  static PrayerTimes fromJson(Map<String, dynamic> json) => PrayerTimes(
        timings: Map<String, String>.from(json['timings'] as Map),
        hijri: json['hijri'] as String,
        city: json['city'] is String ? json['city'] as String : PrayerLocation.cairo.displayName,
        countryCode: json['countryCode'] is String ? json['countryCode'] as String : 'EG',
        latitude: json['latitude'] is num ? (json['latitude'] as num).toDouble() : 30.06263,
        longitude: json['longitude'] is num ? (json['longitude'] as num).toDouble() : 31.24967,
        locationKey: json['locationKey'] is String ? json['locationKey'] as String : 'city:360630',
        methodId: json['methodId'] is num ? (json['methodId'] as num).toInt() : 5,
        followsDevice: json['followsDevice'] == true,
      );
}

/// Every time in the daily table, including sunrise.
const List<({String key, String name})> kPrayers = <({String key, String name})>[
  (key: 'Fajr', name: 'الفجر'),
  (key: 'Sunrise', name: 'الشروق'),
  (key: 'Dhuhr', name: 'الظهر'),
  (key: 'Asr', name: 'العصر'),
  (key: 'Maghrib', name: 'المغرب'),
  (key: 'Isha', name: 'العشاء'),
];

/// The five obligatory prayers. Sunrise is not a prayer.
const List<({String key, String name})> kObligatoryPrayers = <({String key, String name})>[
  (key: 'Fajr', name: 'الفجر'),
  (key: 'Dhuhr', name: 'الظهر'),
  (key: 'Asr', name: 'العصر'),
  (key: 'Maghrib', name: 'المغرب'),
  (key: 'Isha', name: 'العشاء'),
];

const List<String> kHijriMonths = <String>[
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];
