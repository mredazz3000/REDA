import 'dart:async';

import 'package:flutter/services.dart';

/// حالة صلاحية الموقع كما بترجع من أندرويد.
enum LocationPermission {
  granted,

  /// المستخدم رفض، ولسه ممكن نسأله تاني.
  denied,

  /// المستخدم رفض نهائي («متسألش تاني»)، والحل إنه يفتح إعدادات التطبيق.
  deniedForever,

  /// ممنوع من النظام نفسه (حساب عمل أو قيود أبوية).
  restricted,

  /// الصلاحية موجودة بس خدمات الموقع (GPS) مقفولة من الإعدادات.
  serviceDisabled,
}

/// قراءة موقع واحدة.
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final DateTime timestamp;

  static LocationFix? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final Object? lat = raw['latitude'];
    final Object? lon = raw['longitude'];
    if (lat is! num || lon is! num) return null;
    final Object? accuracy = raw['accuracy'];
    final Object? stamp = raw['timestampMillis'];
    return LocationFix(
      latitude: lat.toDouble(),
      longitude: lon.toDouble(),
      accuracyMeters: accuracy is num ? accuracy.toDouble() : 0,
      timestamp: stamp is num
          ? DateTime.fromMillisecondsSinceEpoch(stamp.toInt())
          : DateTime.now(),
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracyMeters,
        'timestampMillis': timestamp.millisecondsSinceEpoch,
      };
}

/// جودة قراءة البوصلة زي ما بيقولها حساس أندرويد.
enum CompassAccuracy {
  high,
  medium,
  low,
  unreliable,
  unknown;

  static CompassAccuracy fromName(Object? name) {
    switch (name) {
      case 'high':
        return CompassAccuracy.high;
      case 'medium':
        return CompassAccuracy.medium;
      case 'low':
        return CompassAccuracy.low;
      case 'unreliable':
        return CompassAccuracy.unreliable;
      default:
        return CompassAccuracy.unknown;
    }
  }

  /// هل القراءة دي محتاجة معايرة قبل ما نعتمد عليها؟
  bool get needsCalibration =>
      this == CompassAccuracy.low || this == CompassAccuracy.unreliable;

  String get label {
    switch (this) {
      case CompassAccuracy.high:
        return 'دقيقة';
      case CompassAccuracy.medium:
        return 'مقبولة';
      case CompassAccuracy.low:
        return 'ضعيفة';
      case CompassAccuracy.unreliable:
        return 'مش موثوقة';
      case CompassAccuracy.unknown:
        return 'مش معروف';
    }
  }
}

/// قراءة بوصلة واحدة: الاتجاه الحقيقي عن الشمال (مش المغناطيسي).
class CompassReading {
  const CompassReading({
    required this.headingDegrees,
    required this.accuracy,
    this.declinationDegrees,
  });

  final double headingDegrees;
  final CompassAccuracy accuracy;

  /// الفرق بين الشمال المغناطيسي والحقيقي في مكانك، لو النظام عرفه.
  final double? declinationDegrees;

  static CompassReading? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final Object? heading = raw['heading'];
    if (heading is! num) return null;
    final Object? declination = raw['declination'];
    return CompassReading(
      headingDegrees: heading.toDouble(),
      accuracy: CompassAccuracy.fromName(raw['accuracy']),
      declinationDegrees: declination is num ? declination.toDouble() : null,
    );
  }
}

/// خطأ واضح من طبقة الجهاز، ومعه سبب مفهوم.
class QiblaException implements Exception {
  const QiblaException(this.code, this.message);

  /// واحد من: permission_denied, permission_denied_forever, services_disabled,
  /// location_unavailable, timeout, no_compass, unknown.
  final String code;
  final String message;

  @override
  String toString() => message;
}

/// كل حاجة محتاجة الجهاز: الموقع والصلاحيات والبوصلة.
///
/// الشاشة بتتعامل مع الواجهة دي بس، عشان الاختبارات تقدر تحط نسخة وهمية
/// وتجرّب كل الحالات (رفض، مفيش بوصلة، مفيش موقع) من غير موبايل.
abstract class QiblaPlatform {
  Future<LocationPermission> checkLocationPermission();

  Future<LocationPermission> requestLocationPermission();

  /// آخر موقع معروف من النظام، من غير ما نستنى قراءة جديدة.
  Future<LocationFix?> lastKnownLocation();

  /// قراءة موقع جديدة، بحد أقصى [timeout].
  Future<LocationFix> requestLocation({Duration timeout});

  Future<bool> hasCompass();

  /// قراءات البوصلة المستمرة. لازم تتقفل لما الشاشة تتقفل.
  Stream<CompassReading> compassReadings();

  Future<void> openAppSettings();

  Future<void> openLocationSettings();
}

/// التنفيذ الحقيقي فوق القنوات اللي في أندرويد (MainActivity + QiblaChannel).
class MethodChannelQiblaPlatform implements QiblaPlatform {
  MethodChannelQiblaPlatform({
    MethodChannel? methods,
    EventChannel? compass,
  })  : _methods = methods ?? const MethodChannel('reda/qibla'),
        _compass = compass ?? const EventChannel('reda/qibla/compass');

  final MethodChannel _methods;
  final EventChannel _compass;

  static LocationPermission _permission(Object? value) {
    switch (value) {
      case 'granted':
        return LocationPermission.granted;
      case 'denied':
        return LocationPermission.denied;
      case 'deniedForever':
        return LocationPermission.deniedForever;
      case 'restricted':
        return LocationPermission.restricted;
      case 'serviceDisabled':
        return LocationPermission.serviceDisabled;
      default:
        return LocationPermission.denied;
    }
  }

  QiblaException _error(Object error) {
    if (error is QiblaException) return error;
    if (error is PlatformException) {
      return QiblaException(
        error.code,
        (error.message == null || error.message!.isEmpty)
            ? 'حصل خطأ وإحنا بنقرا من حسّاسات الموبايل.'
            : error.message!,
      );
    }
    return const QiblaException('unknown', 'حصل خطأ وإحنا بنقرا من حسّاسات الموبايل.');
  }

  @override
  Future<LocationPermission> checkLocationPermission() async {
    try {
      final Object? result = await _methods.invokeMethod<Object?>('checkPermission');
      return _permission(result);
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<LocationPermission> requestLocationPermission() async {
    try {
      final Object? result = await _methods.invokeMethod<Object?>('requestPermission');
      return _permission(result);
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<LocationFix?> lastKnownLocation() async {
    try {
      final Object? result = await _methods.invokeMethod<Object?>('lastKnownLocation');
      return LocationFix.fromMap(result);
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<LocationFix> requestLocation({Duration timeout = const Duration(seconds: 20)}) async {
    try {
      final Object? result = await _methods.invokeMethod<Object?>('requestLocation', <String, Object?>{
        'timeoutMillis': timeout.inMilliseconds,
      });
      final LocationFix? fix = LocationFix.fromMap(result);
      if (fix == null) {
        throw const QiblaException('location_unavailable', 'مقدرناش نحدد موقعك دلوقتي.');
      }
      return fix;
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<bool> hasCompass() async {
    try {
      final Object? result = await _methods.invokeMethod<Object?>('hasCompass');
      return result == true;
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Stream<CompassReading> compassReadings() => _compass
      .receiveBroadcastStream()
      .map(CompassReading.fromMap)
      .where((CompassReading? reading) => reading != null)
      .cast<CompassReading>();

  @override
  Future<void> openAppSettings() async {
    await _methods.invokeMethod<void>('openAppSettings');
  }

  @override
  Future<void> openLocationSettings() async {
    await _methods.invokeMethod<void>('openLocationSettings');
  }
}
