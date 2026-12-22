import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'qibla_math.dart';
import 'qibla_platform.dart';

/// الحالة الأساسية للشاشة: هل عندنا إحداثيات نحسب منها، ولا لأ.
enum QiblaPhase {
  loading,

  /// عندنا إحداثيات، فبنعرض قبلة حقيقية.
  ready,

  /// مفيش صلاحية ومفيش موقع محفوظ.
  permissionDenied,

  /// رفض نهائي («متسألش تاني») ومفيش موقع محفوظ.
  permissionDeniedForever,

  /// الصلاحية موجودة بس مقدرناش نجيب موقع ومفيش موقع محفوظ.
  locationUnavailable,
}

/// تنبيه إضافي ممكن يظهر مع القبلة (مش بديل عنها).
enum QiblaNotice {
  none,

  /// الصلاحية مرفوضة، والقبلة محسوبة من موقع محفوظ من قبل.
  permissionDenied,

  /// الرفض نهائي، والقبلة محسوبة من موقع محفوظ من قبل.
  permissionDeniedForever,

  /// خدمات الموقع (GPS) مقفولة من إعدادات الموبايل.
  servicesDisabled,

  /// مقدرناش نجيب موقع دلوقتي، والقبلة محسوبة من آخر موقع محفوظ.
  locationUnavailable,

  /// بنستخدم موقع محفوظ من آخر مرة.
  usingSavedLocation,
}

/// عقل شاشة القبلة: بيطلب الموقع وقت فتح الشاشة بس، بيحفظ آخر إحداثيات،
/// وبيدير قراءات البوصلة.
class QiblaController extends ChangeNotifier {
  QiblaController({
    QiblaPlatform? platform,
    Future<SharedPreferences> Function()? preferences,
    DateTime Function()? clock,
  })  : _platform = platform ?? MethodChannelQiblaPlatform(),
        _preferences = preferences ?? SharedPreferences.getInstance,
        _clock = clock ?? DateTime.now;

  static const String _latKey = 'qibla.latitude';
  static const String _lonKey = 'qibla.longitude';
  static const String _atKey = 'qibla.savedAtMillis';

  /// أقل من كده بنعتبر الموقع حديث ومش محتاجين قراءة جديدة.
  static const Duration _freshEnough = Duration(minutes: 15);

  final QiblaPlatform _platform;
  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _clock;

  StreamSubscription<CompassReading>? _subscription;
  bool _disposed = false;
  bool _started = false;

  QiblaPhase _phase = QiblaPhase.loading;
  QiblaNotice _notice = QiblaNotice.none;
  String? _message;

  double? _latitude;
  double? _longitude;
  double? _accuracyMeters;
  DateTime? _locationAt;
  double? _bearing;
  double? _distanceKm;

  bool? _compassAvailable;
  String? _compassProblem;
  double? _heading;
  CompassAccuracy _compassAccuracy = CompassAccuracy.unknown;
  bool _hasHeading = false;

  QiblaPhase get phase => _phase;
  QiblaNotice get notice => _notice;
  String? get message => _message;
  double? get latitude => _latitude;
  double? get longitude => _longitude;
  double? get accuracyMeters => _accuracyMeters;
  DateTime? get locationAt => _locationAt;
  double? get bearing => _bearing;
  double? get distanceKm => _distanceKm;
  bool? get compassAvailable => _compassAvailable;
  String? get compassProblem => _compassProblem;
  double? get heading => _heading;
  CompassAccuracy get compassAccuracy => _compassAccuracy;
  bool get hasHeading => _hasHeading;

  /// هل السهم المفروض يتحرك؟ لا لو مفيش قبلة، ولا لو مفيش بوصلة، ولا لو
  /// الحساس لسه مابلّغش عن قراءة.
  bool get showsNeedle => _bearing != null && _compassAvailable == true && _hasHeading;

  /// هل البوصلة محتاجة معايرة؟
  bool get needsCalibration => _compassAccuracy.needsCalibration;

  /// زاوية السهم الحالية بالدرجات، أو null لو مفيش سهم.
  double? get needleAngle {
    final double? qibla = _bearing;
    final double? current = _heading;
    if (qibla == null || current == null) return null;
    return needleDegrees(bearing: qibla, heading: current);
  }

  /// زاوية قرص البوصلة بالدرجات.
  double get dialAngle => dialDegrees(_heading ?? 0);

  /// بتتنادى مرة واحدة لما الشاشة تتفتح.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    _phase = QiblaPhase.loading;
    _notify();
    await _listenToCompass();
    await _locate();
  }

  /// إعادة المحاولة من زرار «جرّب تاني».
  Future<void> retry() async {
    if (_disposed) return;
    _started = false;
    _notice = QiblaNotice.none;
    _message = null;
    await start();
  }

  Future<void> _listenToCompass() async {
    try {
      final bool available = await _platform.hasCompass();
      if (_disposed) return;
      _compassAvailable = available;
      if (!available) {
        _compassProblem = 'الموبايل ده مفيهوش بوصلة مغناطيسية، فمفيش سهم بيتحرك. '
            'الزاوية اللي فوق محسوبة من موقعك وهي صح.';
        _notify();
        return;
      }
      _subscription = _platform.compassReadings().listen(
        (CompassReading reading) {
          if (_disposed) return;
          _heading = reading.headingDegrees;
          _compassAccuracy = reading.accuracy;
          _hasHeading = true;
          _compassProblem = null;
          _notify();
        },
        onError: (Object error) {
          if (_disposed) return;
          _compassAvailable = false;
          _hasHeading = false;
          _compassProblem = 'حسّاس البوصلة مابقاش بيرد. اقفل الشاشة وافتحها تاني.';
          _notify();
        },
        cancelOnError: false,
      );
    } on QiblaException catch (error) {
      if (_disposed) return;
      _compassAvailable = false;
      _compassProblem = error.message;
      _notify();
    }
  }

  Future<void> _locate() async {
    LocationPermission permission;
    try {
      permission = await _platform.checkLocationPermission();
      if (permission == LocationPermission.denied) {
        // الطلب بيحصل هنا بس، وقت فتح الشاشة، مش وقت تشغيل التطبيق.
        permission = await _platform.requestLocationPermission();
      }
    } on QiblaException catch (error) {
      permission = LocationPermission.denied;
      _message = error.message;
    }
    if (_disposed) return;

    switch (permission) {
      case LocationPermission.granted:
        await _locateFresh();
      case LocationPermission.denied:
        await _useSavedOr(QiblaPhase.permissionDenied, QiblaNotice.permissionDenied,
            'صلاحية الموقع مرفوضة، فمقدرناش نحسب قبلة من مكانك.');
      case LocationPermission.deniedForever:
        await _useSavedOr(
            QiblaPhase.permissionDeniedForever,
            QiblaNotice.permissionDeniedForever,
            'صلاحية الموقع مرفوضة نهائي. لازم تسمح بيها من إعدادات التطبيق.');
      case LocationPermission.restricted:
        await _useSavedOr(QiblaPhase.permissionDenied, QiblaNotice.permissionDenied,
            'الموقع ممنوع على التطبيق ده من النظام.');
      case LocationPermission.serviceDisabled:
        await _useSavedOr(QiblaPhase.locationUnavailable, QiblaNotice.servicesDisabled,
            'خدمات الموقع مقفولة من إعدادات الموبايل.');
    }
  }

  Future<void> _locateFresh() async {
    LocationFix? fix;
    try {
      fix = await _platform.lastKnownLocation();
    } on QiblaException {
      fix = null;
    }
    if (_disposed) return;

    final bool fresh = fix != null && _clock().difference(fix.timestamp) < _freshEnough;
    if (!fresh) {
      try {
        fix = await _platform.requestLocation(timeout: const Duration(seconds: 20));
      } on QiblaException catch (error) {
        _message = error.message;
      }
    }
    if (_disposed) return;

    if (fix != null) {
      await _applyFix(fix, usingSaved: false, notice: QiblaNotice.none);
      return;
    }
    await _useSavedOr(QiblaPhase.locationUnavailable, QiblaNotice.locationUnavailable,
        'مقدرناش نحدد موقعك دلوقتي.');
  }

  Future<void> _applyFix(
    LocationFix fix, {
    required bool usingSaved,
    required QiblaNotice notice,
  }) async {
    _latitude = fix.latitude;
    _longitude = fix.longitude;
    _accuracyMeters = fix.accuracyMeters;
    _locationAt = fix.timestamp;
    _bearing = qiblaBearing(latitude: fix.latitude, longitude: fix.longitude);
    _distanceKm = distanceToKaabaKm(latitude: fix.latitude, longitude: fix.longitude);
    _phase = QiblaPhase.ready;
    _notice = usingSaved ? _savedNotice(notice) : notice;
    if (!usingSaved) await _save(fix);
    _notify();
  }

  QiblaNotice _savedNotice(QiblaNotice notice) {
    if (notice == QiblaNotice.none) return QiblaNotice.usingSavedLocation;
    return notice;
  }

  /// مفيش إحداثيات جديدة: نستخدم آخر موقع محفوظ لو موجود، وإلا نوضّح السبب.
  Future<void> _useSavedOr(QiblaPhase fallback, QiblaNotice notice, String reason) async {
    final LocationFix? saved = await _savedFix();
    if (_disposed) return;
    if (saved != null) {
      await _applyFix(saved, usingSaved: true, notice: notice);
      return;
    }
    _phase = fallback;
    _notice = notice;
    _message = reason;
    _notify();
  }

  Future<LocationFix?> _savedFix() async {
    try {
      final SharedPreferences prefs = await _preferences();
      final double? lat = prefs.getDouble(_latKey);
      final double? lon = prefs.getDouble(_lonKey);
      if (lat == null || lon == null) return null;
      final int? at = prefs.getInt(_atKey);
      return LocationFix(
        latitude: lat,
        longitude: lon,
        accuracyMeters: 0,
        timestamp: at == null ? DateTime.fromMillisecondsSinceEpoch(0) : DateTime.fromMillisecondsSinceEpoch(at),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(LocationFix fix) async {
    try {
      final SharedPreferences prefs = await _preferences();
      await prefs.setDouble(_latKey, fix.latitude);
      await prefs.setDouble(_lonKey, fix.longitude);
      await prefs.setInt(_atKey, _clock().millisecondsSinceEpoch);
    } catch (_) {
      // الحفظ للراحة بس: لو فشل، الشاشة بتفضل شغالة بالقراءة الحالية.
    }
  }

  Future<void> openAppSettings() => _platform.openAppSettings();

  Future<void> openLocationSettings() => _platform.openLocationSettings();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
