import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../location/location_gate.dart';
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

/// عقل شاشة القبلة: بيطلب الموقع وقت فتح الشاشة بس (من [LocationGate]، نفس
/// المسار اللي شاشة المساجد بتستخدمه)، بيحفظ آخر إحداثيات، وبيدير قراءات البوصلة.
class QiblaController extends ChangeNotifier {
  QiblaController({
    QiblaPlatform? platform,
    this.preferences,
    this.clock,
  }) : _platform = platform ?? MethodChannelQiblaPlatform();

  final QiblaPlatform _platform;
  final Future<SharedPreferences> Function()? preferences;
  final DateTime Function()? clock;

  late final LocationGate _location = LocationGate(
    platform: _platform,
    preferences: preferences,
    clock: clock,
  );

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
  double? _smoothedHeading;
  CompassAccuracy _compassAccuracy = CompassAccuracy.unknown;
  bool _hasHeading = false;
  bool _aligned = false;
  bool _refreshing = false;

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

  /// اتجاه الموبايل بعد التنعيم: ده اللي السهم بيمشي عليه، عشان ما يترعشش.
  double? get smoothedHeading => _smoothedHeading;
  CompassAccuracy get compassAccuracy => _compassAccuracy;
  bool get hasHeading => _hasHeading;
  bool get isRefreshing => _refreshing;

  /// هل السهم المفروض يتحرك؟ لا لو مفيش قبلة، ولا لو مفيش بوصلة، ولا لو
  /// الحساس لسه مابلّغش عن قراءة.
  bool get showsNeedle => _bearing != null && _compassAvailable == true && _hasHeading;

  /// هل البوصلة محتاجة معايرة؟
  bool get needsCalibration => _compassAccuracy.needsCalibration;

  /// هل نثق في اتجاه الموبايل؟
  ///
  /// الزاوية نفسها (القبلة بالدرجات) محسوبة من الإحداثيات ودايمًا مظبوطة؛
  /// اللي ممكن يبقى غلط هو اتجاه الموبايل اللي جاي من الحساس. عشان كده ما
  /// بنقولش للمستخدم «متجه على القبلة» غير لما الحساس يقول إن قراءته دقيقة
  /// أو مقبولة. قراءة ضعيفة أو مش موثوقة أو مجهولة = اتجاه تقديري.
  bool get directionTrusted =>
      _compassAvailable == true &&
      _hasHeading &&
      (_compassAccuracy == CompassAccuracy.high || _compassAccuracy == CompassAccuracy.medium);

  /// هل الموبايل متجه على القبلة دلوقتي؟ (بتتحسب بالهيستيريسيس تحت.)
  bool get isAligned => _aligned && directionTrusted;

  /// زاوية السهم الحالية بالدرجات، أو null لو مفيش سهم.
  double? get needleAngle {
    final double? qibla = _bearing;
    final double? current = _smoothedHeading ?? _heading;
    if (qibla == null || current == null) return null;
    return needleDegrees(bearing: qibla, heading: current);
  }

  /// قد إيه لسه محتاج يلف الموبايل، مقرّبة لأقرب ٥ درجات (موجب = يمين).
  double? get turnAngle {
    final double? needle = needleAngle;
    if (needle == null) return null;
    return turnDegrees(needle);
  }

  /// زاوية قرص البوصلة بالدرجات.
  double get dialAngle => dialDegrees(_smoothedHeading ?? _heading ?? 0);

  /// هل الموقع المحفوظ قديم كفاية إننا نطلب قراءة جديدة لما الشاشة ترجع تاني؟
  static const Duration locationStaleAfter = Duration(minutes: 10);

  bool get locationIsStale {
    final DateTime? at = _locationAt;
    if (at == null) return false;
    return _now().difference(at) > locationStaleAfter;
  }

  DateTime _now() => (clock ?? DateTime.now)();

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

  /// Fetches a fresh location through the same gate used by the Qibla screen.
  /// It does not start the compass stream or reuse a saved fallback fix.
  Future<LocationFix> requestCurrentLocation() async {
    final LocationResult result = await _location.acquire();
    final LocationFix? fix = result.fix;
    if (result.outcome == LocationOutcome.ready && fix != null && !result.usingSaved) {
      return fix;
    }
    throw QiblaException(
      'location_unavailable',
      result.message ?? 'مقدرناش نحدد موقعك دلوقتي.',
    );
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
          _smoothedHeading = smoothHeading(previous: _smoothedHeading, next: reading.headingDegrees);
          _compassAccuracy = reading.accuracy;
          _hasHeading = true;
          _compassProblem = null;
          _updateAlignment();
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

  /// بيحدّث حالة «متجه على القبلة» بالهيستيريسيس: بندخل عند ٣ درجات وبنطلع
  /// عند ٦ درجات، عشان الحالة ما ترفرفش مع اهتزاز بسيط في الإيد.
  void _updateAlignment() {
    if (!directionTrusted) {
      _aligned = false;
      return;
    }
    final double? needle = needleAngle;
    if (needle == null) {
      _aligned = false;
      return;
    }
    final double difference = shortestTurn(from: 0, to: needle).abs();
    _aligned = _aligned
        ? difference <= kAlignedReleaseDegrees
        : difference <= kAlignedToleranceDegrees;
  }

  /// إعادة قراءة الموقع من غير ما نعيد بناء الشاشة: بيرجع يحسب القبلة
  /// والمسافة على الإحداثيات الجديدة (المستخدم ممكن يكون اتحرك).
  Future<void> refreshLocation() async {
    if (_disposed || _refreshing) return;
    _refreshing = true;
    _notify();
    try {
      await _acquireAndApply(forceFresh: true);
    } finally {
      _refreshing = false;
      _notify();
    }
  }

  /// لما الشاشة ترجع من الخلفية: نحدّث الموقع لو قديم، أو لو الحالة مش جاهزة
  /// (مثلاً المستخدم راح الإعدادات وسمح بالموقع).
  Future<void> refreshIfStale() async {
    if (_phase != QiblaPhase.ready || locationIsStale) {
      await refreshLocation();
    }
  }

  Future<void> _locate() => _acquireAndApply();

  Future<void> _acquireAndApply({bool forceFresh = false}) async {
    final LocationResult result = await _location.acquire(forceFresh: forceFresh);
    if (_disposed) return;
    _message = result.message;

    switch (result.outcome) {
      case LocationOutcome.ready:
        await _applyFix(result.fix!, usingSaved: result.usingSaved, notice: QiblaNotice.none);
      case LocationOutcome.permissionDenied:
        await _applyOrExplain(result, QiblaPhase.permissionDenied, QiblaNotice.permissionDenied);
      case LocationOutcome.permissionDeniedForever:
        await _applyOrExplain(
            result, QiblaPhase.permissionDeniedForever, QiblaNotice.permissionDeniedForever);
      case LocationOutcome.restricted:
        await _applyOrExplain(result, QiblaPhase.permissionDenied, QiblaNotice.permissionDenied);
      case LocationOutcome.servicesDisabled:
        await _applyOrExplain(
            result, QiblaPhase.locationUnavailable, QiblaNotice.servicesDisabled);
      case LocationOutcome.unavailable:
        await _applyOrExplain(
            result, QiblaPhase.locationUnavailable, QiblaNotice.locationUnavailable);
    }
  }

  /// مفيش قراءة جديدة: نستخدم الموقع المحفوظ لو موجود، وإلا نوضّح السبب.
  Future<void> _applyOrExplain(
    LocationResult result,
    QiblaPhase phase,
    QiblaNotice notice,
  ) async {
    final LocationFix? fix = result.fix;
    if (fix != null) {
      await _applyFix(fix, usingSaved: true, notice: notice);
      return;
    }
    _phase = phase;
    _notice = notice;
    _message = result.message;
    _notify();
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
    _updateAlignment();
    _notify();
  }

  QiblaNotice _savedNotice(QiblaNotice notice) {
    if (notice == QiblaNotice.none) return QiblaNotice.usingSavedLocation;
    return notice;
  }

  Future<void> openAppSettings() => _location.openAppSettings();

  Future<void> openLocationSettings() => _location.openLocationSettings();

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
