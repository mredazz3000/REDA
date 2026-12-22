import '../../quran/quran_models.dart' show arabicNumber;
import '../qibla/qibla_math.dart' show arabicDecimalPoint, compassLabel;

/// مسجد واحد جاي من خريطة OpenStreetMap.
class Mosque {
  const Mosque({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  /// معرّف العنصر في الخريطة: `node/123` أو `way/456`.
  final String id;

  /// الاسم المسجل على الخريطة، أو null لو العنصر من غير اسم.
  final String? name;

  final double latitude;
  final double longitude;

  /// اسم للعرض. لو الخريطة مفيهاش اسم، بنقول كده بصراحة بدل ما نخترع اسم.
  String get displayName {
    final String? value = name?.trim();
    if (value == null || value.isEmpty) return 'مسجد من غير اسم مسجل على الخريطة';
    return value;
  }

  bool get hasName {
    final String? value = name?.trim();
    return value != null && value.isNotEmpty;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'lat': latitude,
        'lon': longitude,
      };

  static Mosque? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? lat = raw['lat'];
    final Object? lon = raw['lon'];
    if (id is! String || lat is! num || lon is! num) return null;
    final Object? name = raw['name'];
    return Mosque(
      id: id,
      name: name is String ? name : null,
      latitude: lat.toDouble(),
      longitude: lon.toDouble(),
    );
  }
}

/// مسجد مع المسافة والاتجاه من مكان المستخدم.
class MosqueHit {
  const MosqueHit({
    required this.mosque,
    required this.distanceKm,
    required this.bearing,
  });

  final Mosque mosque;
  final double distanceKm;

  /// اتجاه المسجد من المستخدم بالدرجات عن الشمال.
  final double bearing;

  String get distanceLabel => mosqueDistanceLabel(distanceKm);
  String get directionLabel => compassLabel(bearing);
}

/// المسافة بالأرقام العربية: «٤٢٠ م» أو «١٫٣ كم».
///
/// أقل من كيلومتر بنقرّب لأقرب ١٠ متر، وأكبر من ١٠ كم بنقرّب لكيلومتر صحيح،
/// عشان الرقم يبقى صادق من غير ما يدّعي دقة مش موجودة.
String mosqueDistanceLabel(double km) {
  if (km.isNaN || km < 0) return '—';
  if (km < 1) {
    final int meters = (km * 1000 / 10).round() * 10;
    return '${arabicNumber(meters < 10 ? 10 : meters)} م';
  }
  if (km < 10) {
    return '${arabicNumber(arabicDecimalPoint(km.toStringAsFixed(1)))} كم';
  }
  return '${arabicNumber(km.round())} كم';
}
