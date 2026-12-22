/// بيانات مواقيت الصلاة والتاريخ الهجري، ونماذج الصلوات.
library;

/// مواقيت اليوم كما بترجع من الخادم، مع التاريخ الهجري.
class PrayerTimes {
  const PrayerTimes({
    required this.timings,
    required this.hijri,
    required this.city,
  });

  /// المفاتيح: Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha — القيم بصيغة HH:mm.
  final Map<String, String> timings;
  final String hijri;
  final String city;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'timings': timings,
        'hijri': hijri,
        'city': city,
      };

  static PrayerTimes fromJson(Map<String, dynamic> json) => PrayerTimes(
        timings: Map<String, String>.from(json['timings'] as Map),
        hijri: json['hijri'] as String,
        city: json['city'] as String,
      );
}

/// كل أوقات اليوم، بما فيها الشروق، لعرضها في الجدول.
const List<({String key, String name})> kPrayers = <({String key, String name})>[
  (key: 'Fajr', name: 'الفجر'),
  (key: 'Sunrise', name: 'الشروق'),
  (key: 'Dhuhr', name: 'الظهر'),
  (key: 'Asr', name: 'العصر'),
  (key: 'Maghrib', name: 'المغرب'),
  (key: 'Isha', name: 'العشاء'),
];

/// الصلوات الخمس المفروضة.
///
/// الشروق بيظهر في الجدول بوقته، بس هو مش صلاة، فمينفعش يظهر كـ«الصلاة الجاية».
const List<({String key, String name})> kObligatoryPrayers =
    <({String key, String name})>[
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
