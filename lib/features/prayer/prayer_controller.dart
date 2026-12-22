import 'package:material_ui/material_ui.dart';

import 'prayer_models.dart';
import 'prayer_service.dart';

/// حالة مواقيت الصلاة المشتركة بين الرئيسية وصفحة المواقيت.
class PrayerController extends ChangeNotifier {
  PrayerController({PrayerService? service}) : _service = service ?? PrayerService();

  final PrayerService _service;

  PrayerTimes? _times;
  String? _error;
  bool _loading = false;
  bool _fromCache = false;
  DateTime? _updatedAt;
  bool _disposed = false;
  bool _started = false;

  PrayerTimes? get times => _times;
  String? get error => _error;
  bool get loading => _loading;
  bool get fromCache => _fromCache;
  DateTime? get updatedAt => _updatedAt;

  /// بيقرا النسخة المحفوظة الأول، وبعدين بيحدّث من الشبكة.
  Future<void> load() async {
    if (_started) return;
    _started = true;
    final PrayerTimes? cached = await _service.load();
    if (cached != null && !_disposed) {
      _times = cached;
      _fromCache = true;
      _notify();
    }
    await refresh();
  }

  Future<void> refresh() async {
    if (_disposed) return;
    _loading = true;
    _error = null;
    _notify();
    try {
      final PrayerTimes fresh = await _service.fetch();
      await _service.save(fresh);
      if (_disposed) return;
      _times = fresh;
      _fromCache = false;
      _updatedAt = DateTime.now();
    } catch (error) {
      if (_disposed) return;
      _error = friendlyPrayerError(error);
    } finally {
      if (!_disposed) {
        _loading = false;
        _notify();
      }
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
