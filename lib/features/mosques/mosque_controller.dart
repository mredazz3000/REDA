import 'package:material_ui/material_ui.dart';

import '../location/location_gate.dart';
import '../qibla/qibla_platform.dart' show LocationFix;
import 'mosque_models.dart';
import 'mosque_platform.dart';
import 'mosque_service.dart';

/// حالة شاشة المساجد. كل حالة ليها رسالة مختلفة، ومفيش حالة بتدّعي نتايج.
enum MosquePhase {
  loading,
  ready,
  noResults,
  permissionDenied,
  permissionDeniedForever,
  locationUnavailable,
  servicesDisabled,
  offline,
  failed,
}

/// عقل شاشة المساجد: موقع من [LocationGate] (نفس مسار شاشة القبلة)، بعدها بحث
/// في OpenStreetMap، مع نسخة محفوظة على الجهاز.
class MosqueController extends ChangeNotifier {
  MosqueController({
    MosqueService? service,
    LocationGate? location,
    MapsPlatform? maps,
    DateTime Function()? clock,
  })  : _service = service ?? MosqueService(clock: clock),
        _location = location ?? LocationGate(clock: clock),
        _maps = maps ?? const MethodChannelMapsPlatform();

  final MosqueService _service;
  final LocationGate _location;
  final MapsPlatform _maps;

  bool _disposed = false;
  bool _started = false;

  MosquePhase _phase = MosquePhase.loading;
  List<MosqueHit> _hits = const <MosqueHit>[];
  bool _usingSavedLocation = false;
  bool _fromCache = false;
  DateTime? _cachedAt;
  DateTime? _dataTimestamp;
  String? _message;
  String? _problem;
  String? _coordinates;

  MosquePhase get phase => _phase;
  List<MosqueHit> get hits => _hits;
  bool get usingSavedLocation => _usingSavedLocation;
  bool get fromCache => _fromCache;
  DateTime? get cachedAt => _cachedAt;
  DateTime? get dataTimestamp => _dataTimestamp;
  String? get message => _message;
  String? get problem => _problem;
  String? get coordinates => _coordinates;
  bool get busy => _phase == MosquePhase.loading;

  /// بتتنادى مرة واحدة لما الشاشة تتفتح. الصلاحية والموقع بيتطلبوا هنا بس.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    _phase = MosquePhase.loading;
    _problem = null;
    _notify();

    final LocationResult result = await _location.acquire();
    if (_disposed) return;
    _message = result.message;
    _usingSavedLocation = result.usingSaved;

    final LocationFix? fix = result.fix;
    if (fix == null) {
      _phase = _phaseFor(result.outcome);
      _notify();
      return;
    }
    _coordinates = '${fix.latitude.toStringAsFixed(4)}، ${fix.longitude.toStringAsFixed(4)}';
    await _load(latitude: fix.latitude, longitude: fix.longitude, force: false);
  }

  /// زرار «جرّب تاني»: بيعيد كل حاجة من الأول، بما فيها الصلاحية.
  Future<void> retry() async {
    if (_disposed) return;
    _started = false;
    await start();
  }

  /// زرار التحديث: بيسيب الموقع زي ما هو، وبيجيب نتايج جديدة من الشبكة.
  Future<void> refresh() async {
    if (_disposed || _phase == MosquePhase.loading) return;
    final LocationFix? saved = await _location.saved();
    if (_disposed) return;
    if (saved == null) {
      await retry();
      return;
    }
    _phase = MosquePhase.loading;
    _problem = null;
    _notify();
    await _load(latitude: saved.latitude, longitude: saved.longitude, force: true);
  }

  Future<void> _load({
    required double latitude,
    required double longitude,
    required bool force,
  }) async {
    try {
      final MosqueSearch search = await _service.search(
        latitude: latitude,
        longitude: longitude,
        forceRefresh: force,
      );
      if (_disposed) return;
      _hits = search.hits;
      _fromCache = search.fromCache;
      _cachedAt = search.cachedAt;
      _dataTimestamp = search.dataTimestamp;
      _problem = search.problem;
      _phase = _hits.isEmpty ? MosquePhase.noResults : MosquePhase.ready;
    } on MosqueException catch (error) {
      if (_disposed) return;
      _hits = const <MosqueHit>[];
      _problem = error.message;
      _phase = error.code == 'offline' ? MosquePhase.offline : MosquePhase.failed;
    }
    _notify();
  }

  /// بيفتح المسجد في تطبيق خرائط. بيرجّع false لو مفيش تطبيق خرائط.
  Future<bool> openInMaps(MosqueHit hit) => _maps.openPlace(
        latitude: hit.mosque.latitude,
        longitude: hit.mosque.longitude,
        label: hit.mosque.displayName,
      );

  Future<void> openAppSettings() => _location.openAppSettings();

  Future<void> openLocationSettings() => _location.openLocationSettings();

  MosquePhase _phaseFor(LocationOutcome outcome) {
    switch (outcome) {
      case LocationOutcome.permissionDenied:
        return MosquePhase.permissionDenied;
      case LocationOutcome.permissionDeniedForever:
        return MosquePhase.permissionDeniedForever;
      case LocationOutcome.restricted:
        return MosquePhase.permissionDenied;
      case LocationOutcome.servicesDisabled:
        return MosquePhase.servicesDisabled;
      case LocationOutcome.unavailable:
      case LocationOutcome.ready:
        return MosquePhase.locationUnavailable;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
