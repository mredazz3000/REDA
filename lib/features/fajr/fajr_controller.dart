import 'package:material_ui/material_ui.dart';

import 'fajr_alarm.dart';
import 'fajr_platform.dart';

/// عقل شاشة منبه الفجر: بيتأكد من الأذون، بيضبط المنبه في النظام، وبيرجّع
/// حالة صادقة (متضبط / مش متضبط / محتاج إذن) بدل ما يدّعي إنه شغال.
class FajrController extends ChangeNotifier {
  FajrController({FajrPlatform? platform, DateTime Function()? clock})
      : _platform = platform ?? MethodChannelFajrPlatform(),
        _clock = clock ?? DateTime.now;

  final FajrPlatform _platform;
  final DateTime Function() _clock;

  FajrStatus? _status;
  String? _fajrHHmm;
  bool _busy = false;
  String? _problem;
  bool _needsExactAlarm = false;
  bool _needsNotifications = false;
  bool _pendingEnable = false;
  bool _disposed = false;

  FajrStatus? get status => _status;
  String? get fajrHHmm => _fajrHHmm;
  bool get busy => _busy;
  String? get problem => _problem;
  bool get needsExactAlarm => _needsExactAlarm;
  bool get needsNotifications => _needsNotifications;
  bool get hasTime => parseHhmm(_fajrHHmm) != null;

  /// المنبه متضبط فعلاً: مفعّل، الإشعارات مسموحة، وفيه منبه مسجّل في النظام.
  bool get armed =>
      _status != null &&
      _status!.enabled &&
      _status!.scheduled &&
      _status!.notificationsGranted;

  /// أول مرة هيضرب فيها المنبه، محسوبة من وقت الفجر الحالي.
  DateTime? get nextTrigger {
    final FajrStatus? status = _status;
    if (status != null && status.nextTriggerAt != null && status.scheduled) {
      return status.nextTriggerAt;
    }
    return nextFajrAt(_fajrHHmm, _clock());
  }

  Future<void> load() async {
    await _refreshStatus();
  }

  /// بيتنادى كل ما مواقيت الصلاة تتحدّث. لو المنبه متضبط على وقت قديم،
  /// بنعيد ضبطه على الوقت الجديد.
  Future<void> setFajrTime(String? hhmm) async {
    if (_disposed) return;
    final bool changed = hhmm != _fajrHHmm;
    _fajrHHmm = hhmm;
    if (!changed) {
      _notify();
      return;
    }
    final FajrStatus? status = _status;
    if (armed && status != null && status.hhmm != hhmm) {
      await _scheduleQuietly();
    }
    _notify();
  }

  /// تشغيل المنبه: بيطلب اللي ممكن يتطلب من جوه التطبيق، وبيوضّح اللي
  /// لازم المستخدم يفتح الإعدادات عشانه.
  Future<void> enable() async {
    if (_disposed || _busy) return;
    final ({int hour, int minute})? time = parseHhmm(_fajrHHmm);
    if (time == null) {
      _problem = 'محتاجين مواقيت الفجر الأول عشان نعرف نضبط المنبه على إيه.';
      _notify();
      return;
    }

    _busy = true;
    _problem = null;
    _notify();

    try {
      FajrStatus status = await _platform.status();

      if (!status.notificationsGranted) {
        final bool granted = await _platform.requestNotifications();
        status = await _platform.status();
        if (!granted || !status.notificationsGranted) {
          _status = status;
          _needsNotifications = true;
          _needsExactAlarm = false;
          _pendingEnable = false;
          _problem = 'صلاحية الإشعارات مرفوضة، والمنبه مش هينفع يشتغل من غيرها. '
              'المنبه مقفول دلوقتي، مش متضبط.';
          return;
        }
        _needsNotifications = false;
      }

      if (status.exactAlarmSupported && !status.exactAlarmAllowed) {
        _status = status;
        _needsExactAlarm = true;
        _pendingEnable = true;
        _problem = 'محتاج إذن «المنبهات والتنبيهات». ده مش سؤال بيظهر في التطبيق، '
            'ده سويتش في إعدادات أندرويد لازم تفتحه بنفسك. المنبه مش متضبط لحد ما تعمله.';
        return;
      }

      _status = await _platform.schedule(hour: time.hour, minute: time.minute);
      _needsExactAlarm = false;
      _pendingEnable = false;
      if (!armed) {
        _problem = 'النظام رفض تسجيل المنبه، فالمنبه مش متضبط.';
      }
    } on FajrException catch (error) {
      _problem = error.message;
      if (error.code == 'exact_alarm_denied') {
        _needsExactAlarm = true;
        _pendingEnable = true;
      }
      if (error.code == 'notifications_denied') _needsNotifications = true;
      await _refreshStatus();
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> disable() async {
    if (_disposed || _busy) return;
    _busy = true;
    _problem = null;
    _notify();
    try {
      _status = await _platform.cancel();
      _needsExactAlarm = false;
      _needsNotifications = false;
      _pendingEnable = false;
    } on FajrException catch (error) {
      _problem = error.message;
      await _refreshStatus();
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// بعد ما المستخدم يرجع من إعدادات أندرويد: بنعيد الفحص، ولو كان مستني
  /// إذن المنبهات واتفعّل، بنكمل الضبط أوتوماتيك.
  Future<void> refresh() async {
    if (_disposed) return;
    await _refreshStatus();
    final FajrStatus? status = _status;
    if (_pendingEnable &&
        status != null &&
        status.notificationsGranted &&
        (!status.exactAlarmSupported || status.exactAlarmAllowed)) {
      await enable();
    }
  }

  Future<void> requestNotificationsAgain() async {
    if (_disposed || _busy) return;
    _busy = true;
    _notify();
    try {
      final bool granted = await _platform.requestNotifications();
      await _refreshStatus();
      if (granted && _needsNotifications) {
        _needsNotifications = false;
        _problem = null;
      }
    } on FajrException catch (error) {
      _problem = error.message;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> openExactAlarmSettings() => _platform.openExactAlarmSettings();
  Future<void> openNotificationSettings() => _platform.openNotificationSettings();
  Future<void> openBatterySettings() => _platform.openBatterySettings();

  Future<void> _scheduleQuietly() async {
    final ({int hour, int minute})? time = parseHhmm(_fajrHHmm);
    if (time == null) return;
    try {
      _status = await _platform.schedule(hour: time.hour, minute: time.minute);
    } on FajrException catch (error) {
      _problem = error.message;
    }
  }

  Future<void> _refreshStatus() async {
    try {
      _status = await _platform.status();
    } on FajrException catch (error) {
      _problem = error.message;
    }
    _notify();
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
