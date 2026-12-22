import 'package:shared_preferences/shared_preferences.dart';

import '../qibla/qibla_platform.dart';

/// نتيجة محاولة الحصول على موقع، بأسبابها المفهومة.
enum LocationOutcome {
  /// عندنا إحداثيات نستخدمها (جديدة، أو محفوظة من قبل لو [LocationResult.usingSaved]).
  ready,

  /// المستخدم رفض الصلاحية، ولسه ممكن نسأله تاني.
  permissionDenied,

  /// المستخدم رفض نهائي («متسألش تاني»)، والحل إنه يفتح إعدادات التطبيق.
  permissionDeniedForever,

  /// الصلاحية ممنوعة على التطبيق من النظام نفسه.
  restricted,

  /// الصلاحية موجودة بس خدمات الموقع مقفولة من إعدادات الموبايل.
  servicesDisabled,

  /// الصلاحية موجودة بس مقدرناش نقرا موقع، ومفيش موقع محفوظ.
  unavailable,
}

/// نتيجة [LocationGate.acquire].
class LocationResult {
  const LocationResult({
    required this.outcome,
    this.fix,
    this.usingSaved = false,
    this.message,
  });

  final LocationOutcome outcome;

  /// الإحداثيات اللي هنشتغل بيها، أو null لو مفيش ولا قراءة ولا موقع محفوظ.
  final LocationFix? fix;

  /// القراءة دي من موقع محفوظ على الجهاز، مش قراءة حالية.
  final bool usingSaved;

  /// سبب مفهوم بالعربي، يظهر للمستخدم في حالة الفشل أو التنبيه.
  final String? message;

  bool get hasFix => fix != null;
}

/// مسار واحد للموقع في التطبيق كله.
///
/// شاشة القبلة وشاشة المساجد بيمشوا من هنا: نفس طلب الصلاحية (وقت فتح الشاشة
/// بس)، نفس قراءة الموقع من [QiblaPlatform]، ونفس الموقع المحفوظ على الجهاز.
/// مفيش مسار تاني بيطلب الموقع، عشان الصلاحية ما تتطلبش مرتين بسلوكين مختلفين.
class LocationGate {
  LocationGate({
    QiblaPlatform? platform,
    Future<SharedPreferences> Function()? preferences,
    DateTime Function()? clock,
  })  : _platform = platform ?? MethodChannelQiblaPlatform(),
        _preferences = preferences ?? SharedPreferences.getInstance,
        _clock = clock ?? DateTime.now;

  /// مفاتيح الموقع المحفوظ. القبلة كانت بتحفظها من الأول، فبنسيبها زي ما هي
  /// عشان الموقع المحفوظ يفضل واحد للشاشتين.
  static const String latitudeKey = 'qibla.latitude';
  static const String longitudeKey = 'qibla.longitude';
  static const String savedAtKey = 'qibla.savedAtMillis';

  /// أقل من كده بنعتبر القراءة حديثة ومش محتاجين نطلب قراءة جديدة.
  static const Duration freshEnough = Duration(minutes: 15);

  static const Duration defaultTimeout = Duration(seconds: 20);

  final QiblaPlatform _platform;
  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _clock;

  /// بيطلب الموقع مرة واحدة. الصلاحية بتتطلب هنا بس، وقت فتح الشاشة.
  ///
  /// [forceFresh] بيتجاهل آخر قراءة معروفة ويطلب قراءة جديدة من الحساس. شاشة
  /// القبلة بتستخدمه لما المستخدم يدوس «حدّث موقعي» أو يرجع للشاشة بعد شوية،
  /// لأنه ممكن يكون اتحرّك من مكانه.
  Future<LocationResult> acquire({
    Duration timeout = defaultTimeout,
    bool forceFresh = false,
  }) async {
    LocationPermission permission;
    String? problem;
    try {
      permission = await _platform.checkLocationPermission();
      if (permission == LocationPermission.denied) {
        permission = await _platform.requestLocationPermission();
      }
    } on QiblaException catch (error) {
      permission = LocationPermission.denied;
      problem = error.message;
    }

    switch (permission) {
      case LocationPermission.granted:
        return _fresh(problem, timeout, forceFresh);
      case LocationPermission.denied:
        return _savedOr(
          LocationOutcome.permissionDenied,
          problem ?? 'صلاحية الموقع مرفوضة، فمقدرناش نحدد مكانك.',
        );
      case LocationPermission.deniedForever:
        return _savedOr(
          LocationOutcome.permissionDeniedForever,
          'صلاحية الموقع مرفوضة نهائي. لازم تسمح بيها من إعدادات التطبيق.',
        );
      case LocationPermission.restricted:
        return _savedOr(
          LocationOutcome.restricted,
          'الموقع ممنوع على التطبيق ده من النظام.',
        );
      case LocationPermission.serviceDisabled:
        return _savedOr(
          LocationOutcome.servicesDisabled,
          'خدمات الموقع مقفولة من إعدادات الموبايل.',
        );
    }
  }

  Future<LocationResult> _fresh(String? problem, Duration timeout, bool forceFresh) async {
    LocationFix? cached;
    try {
      cached = await _platform.lastKnownLocation();
    } on QiblaException {
      cached = null;
    }

    final bool cacheFresh =
        cached != null && _clock().difference(cached.timestamp) < freshEnough;
    if (!forceFresh && cacheFresh) {
      await _save(cached);
      return LocationResult(outcome: LocationOutcome.ready, fix: cached, message: problem);
    }

    LocationFix? fix;
    try {
      fix = await _platform.requestLocation(timeout: timeout);
    } on QiblaException catch (error) {
      problem = error.message;
      fix = null;
    }

    if (fix != null) {
      await _save(fix);
      return LocationResult(outcome: LocationOutcome.ready, fix: fix, message: problem);
    }
    if (forceFresh && cached != null) {
      // طلبنا قراءة جديدة ومجتش: بنفضل على آخر قراءة معروفة، وبنقول إنها قديمة.
      return LocationResult(
        outcome: LocationOutcome.unavailable,
        fix: cached,
        usingSaved: true,
        message: problem ?? 'مقدرناش نحدد موقعك دلوقتي.',
      );
    }
    return _savedOr(
      LocationOutcome.unavailable,
      problem ?? 'مقدرناش نحدد موقعك دلوقتي.',
    );
  }

  /// مفيش إحداثيات جديدة: نستخدم آخر موقع محفوظ لو موجود، وإلا نوضّح السبب.
  Future<LocationResult> _savedOr(LocationOutcome outcome, String reason) async {
    final LocationFix? stored = await saved();
    if (stored != null) {
      return LocationResult(
        outcome: outcome,
        fix: stored,
        usingSaved: true,
        message: reason,
      );
    }
    return LocationResult(outcome: outcome, message: reason);
  }

  /// آخر موقع محفوظ على الجهاز، أو null لو مفيش.
  Future<LocationFix?> saved() async {
    try {
      final SharedPreferences prefs = await _preferences();
      final double? lat = prefs.getDouble(latitudeKey);
      final double? lon = prefs.getDouble(longitudeKey);
      if (lat == null || lon == null) return null;
      final int? at = prefs.getInt(savedAtKey);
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
      await prefs.setDouble(latitudeKey, fix.latitude);
      await prefs.setDouble(longitudeKey, fix.longitude);
      await prefs.setInt(savedAtKey, _clock().millisecondsSinceEpoch);
    } catch (_) {
      // الحفظ للراحة بس: لو فشل، الشاشة بتفضل شغالة بالقراءة الحالية.
    }
  }

  Future<void> openAppSettings() => _platform.openAppSettings();

  Future<void> openLocationSettings() => _platform.openLocationSettings();
}
