import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../qibla/qibla_controller.dart';
import '../qibla/qibla_platform.dart';
import '../settings/settings_store.dart';
import 'city_catalogue.dart';
import 'prayer_location.dart';
import 'prayer_models.dart';
import 'prayer_service.dart';

/// A test seam for the already-authorized Qibla device-location flow.
typedef CurrentPrayerLocationResolver = Future<PrayerLocation> Function();

class PrayerController extends ChangeNotifier {
  PrayerController({
    PrayerService? service,
    SettingsStore? settings,
    this.locationPlatform,
    this.currentLocationResolver,
  })  : _service = service ?? PrayerService(),
        _settings = settings,
        _selection = settings?.prayerLocation ?? PrayerLocation.cairo,
        _location = settings?.prayerLocation ?? PrayerLocation.cairo {
    _settings?.addListener(_onSettingsChanged);
  }

  final PrayerService _service;
  final QiblaPlatform? locationPlatform;
  final CurrentPrayerLocationResolver? currentLocationResolver;
  SettingsStore? _settings;
  QiblaController? _locationController;

  PrayerTimes? _times;
  String? _error;
  bool _loading = false;
  bool _fromCache = false;
  bool _disposed = false;
  bool _started = false;
  int _generation = 0;
  PrayerLocation _selection;
  PrayerLocation _location;
  DateTime? _updatedAt;

  PrayerTimes? get times => _times;
  String? get error => _error;
  bool get loading => _loading;
  bool get fromCache => _fromCache;
  DateTime? get updatedAt => _updatedAt;
  PrayerLocation get location => _location;

  void attachSettings(SettingsStore settings) {
    if (identical(_settings, settings)) return;
    _settings?.removeListener(_onSettingsChanged);
    _settings = settings;
    _selection = settings.prayerLocation;
    _location = _selection;
    settings.addListener(_onSettingsChanged);
  }

  Future<void> load() async {
    if (_started) return;
    _started = true;
    await _activate(_selection);
  }

  Future<void> refresh() async {
    if (_disposed) return;
    _started = true;
    await _activate(_selection);
  }

  Future<void> selectLocation(PrayerLocation location) async {
    if (_disposed) return;
    _selection = location;
    _location = location;
    _times = null;
    _fromCache = false;
    _error = null;
    await _settings?.setPrayerLocation(location);
    await _activate(location);
  }

  /// Called when the user taps the current-location option in the picker.
  Future<bool> selectCurrentLocation() async {
    if (_disposed || _loading) return false;
    _loading = true;
    _error = null;
    _notify();
    try {
      final PrayerLocation fresh = await _resolveCurrentLocation();
      if (_disposed) return false;
      _selection = fresh;
      _location = fresh;
      _times = null;
      _fromCache = false;
      await _settings?.setPrayerLocation(fresh);
      await _settings?.saveResolvedDeviceLocation(fresh);
      final PrayerTimes? cached = await _service.load(fresh);
      if (_disposed) return false;
      _times = cached;
      _fromCache = cached != null;
      await _fetchFor(fresh, ++_generation);
      return _location.followsDevice;
    } catch (error) {
      if (_disposed) return false;
      _error = _errorMessage(error);
      if (_times != null && _fromCache) {
        _error = 'تعذر تحديد موقعك الحالي. المعروض آخر وقت محفوظ لـ ${_times!.city}.';
      }
      return false;
    } finally {
      if (!_disposed) {
        _loading = false;
        _notify();
      }
    }
  }

  void _onSettingsChanged() {
    final PrayerLocation next = _settings?.prayerLocation ?? PrayerLocation.cairo;
    if (next.selectionKey == _selection.selectionKey &&
        next.cacheKey == _selection.cacheKey) {
      return;
    }
    _times = null;
    _fromCache = false;
    _selection = next;
    _location = next;
    _notify();
    _started = true;
    unawaited(_activate(next));
  }

  Future<void> _activate(PrayerLocation selection) async {
    final int generation = ++_generation;
    selection = await _withCityClock(selection);
    if (_isStale(generation)) return;
    _selection = selection;
    _loading = true;
    _error = null;
    _notify();

    final PrayerTimes? selectedCache = await _service.load(selection);
    if (_isStale(generation)) return;
    _location = selection;
    _times = selectedCache;
    _fromCache = selectedCache != null;

    PrayerLocation resolved = selection;
    if (selection.followsDevice) {
      try {
        resolved = await _resolveCurrentLocation();
        if (_isStale(generation)) return;
        _location = resolved;
        _selection = resolved;
        await _settings?.saveResolvedDeviceLocation(resolved);
        if (resolved.cacheKey != selection.cacheKey) {
          final PrayerTimes? resolvedCache = await _service.load(resolved);
          if (_isStale(generation)) return;
          _times = resolvedCache;
          _fromCache = resolvedCache != null;
        }
      } catch (error) {
        if (_isStale(generation)) return;
        _loading = false;
        _error = _times != null
            ? 'تعذر تحديد موقعك الحالي. المعروض آخر وقت محفوظ لـ ${_times!.city}.'
            : _errorMessage(error);
        _notify();
        return;
      }
    }

    await _fetchFor(resolved, generation);
  }

  Future<void> _fetchFor(PrayerLocation location, int generation) async {
    if (_isStale(generation)) return;
    _location = location;
    _loading = true;
    _error = null;
    _notify();
    try {
      final PrayerTimes fresh = await _service.fetch(location);
      await _service.save(fresh);
      if (_isStale(generation)) return;
      _times = fresh;
      _fromCache = false;
      _updatedAt = DateTime.now();
    } catch (error) {
      if (_isStale(generation)) return;
      final PrayerTimes? cached = await _service.load(location);
      if (_isStale(generation)) return;
      _times = cached;
      _fromCache = cached != null;
      _error = cached != null
          ? 'مفيش اتصال. المعروض آخر مواقيت محفوظة لنفس المدينة.'
          : _errorMessage(error);
    } finally {
      if (!_isStale(generation)) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<PrayerLocation> _resolveCurrentLocation() async {
    final CurrentPrayerLocationResolver? resolver = currentLocationResolver;
    if (resolver != null) return resolver();
    _locationController ??= QiblaController(platform: locationPlatform);
    final LocationFix fix = await _locationController!.requestCurrentLocation();
    final PrayerCityCatalogue catalogue = await PrayerCityCatalogue.load();
    final PrayerCity? nearest = catalogue.nearestCity(fix.latitude, fix.longitude);
    return PrayerLocation.fromDevice(
      cityId: nearest?.id,
      cityName: nearest?.localizedName ?? 'موقعك الحالي',
      countryCode: nearest?.countryCode ?? '',
      countryName: nearest?.localizedCountry ?? '',
      latitude: fix.latitude,
      longitude: fix.longitude,
      timeZone: nearest?.timeZone,
    );
  }

  /// المدينة المختارة قبل ما كان التوقيت بيتحفظ معاها (أي اختيار محفوظ من
  /// نسخة أقدم) بتاخد توقيتها من كتالوج المدن المحزّم مرة واحدة، ويتحفظ،
  /// عشان الأذان ما يفضلش على ساعة الموبايل لحد ما يختار المدينة تاني.
  Future<PrayerLocation> _withCityClock(PrayerLocation location) async {
    if (location.timeZone != null) return location;
    final String? cityId = location.cityId;
    if (cityId == null) return location;
    try {
      final PrayerCityCatalogue catalogue = await PrayerCityCatalogue.load();
      final PrayerCity? city = catalogue.cityById(cityId);
      if (city == null) return location;
      final PrayerLocation enriched = location.copyWith(timeZone: city.timeZone);
      await _settings?.setPrayerLocation(enriched);
      return enriched;
    } catch (_) {
      return location;
    }
  }

  String _errorMessage(Object error) =>
      error is QiblaException ? error.message : friendlyPrayerError(error);

  bool _isStale(int generation) => _disposed || generation != _generation;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _settings?.removeListener(_onSettingsChanged);
    _locationController?.dispose();
    super.dispose();
  }
}
