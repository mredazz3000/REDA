import 'package:material_ui/material_ui.dart';

import '../prayer/prayer_controller.dart';
import '../settings/settings_store.dart';
import 'adhan_models.dart';
import 'adhan_platform.dart';
import 'adhan_schedule.dart';
import 'adhan_voices.dart';

/// عقل شاشة الأذان: بيحسب المواقيت على الجهاز، بيسجّلها في النظام، وبيقول
/// الحقيقة عن كل حاجة ناقصة (إشعارات، منبهات دقيقة، صلاحية عدم الإزعاج)
/// بدل ما يدّعي إن الأذان شغال.
class AdhanController extends ChangeNotifier {
  AdhanController({
    required this._settings,
    required this._prayers,
    AdhanPlatform? platform,
    DateTime Function()? clock,
  })  : _platform = platform ?? MethodChannelAdhanPlatform(),
        _clock = clock ?? DateTime.now;

  final SettingsStore _settings;
  final PrayerController _prayers;
  final AdhanPlatform _platform;
  final DateTime Function() _clock;

  AdhanStatus? _status;
  bool _busy = false;
  String? _problem;
  bool _needsExactAlarm = false;
  bool _needsNotifications = false;
  bool _needsDndAccess = false;
  bool _disposed = false;

  AdhanStatus? get status => _status;
  bool get busy => _busy;
  String? get problem => _problem;
  bool get needsExactAlarm => _needsExactAlarm;
  bool get needsNotifications => _needsNotifications;
  bool get needsDndAccess => _needsDndAccess;

  /// الخيارين محفوظين في الإعدادات، والشاشة بتقرأ منهم.
  bool get enabled => _settings.adhanEnabled;
  bool get ringThroughSilent => _settings.adhanRingThroughSilent;

  /// الصوت المختار، وأذان الفجر لوحده.
  AdhanVoice get voice => adhanVoiceFor(_settings.adhanVoiceId);
  bool get fajrVoiceEnabled => _settings.adhanFajrVoice;

  /// الأذان متضبط فعلاً: مفعّل، الإشعارات مسموحة، وفيه أذان مسجّل في النظام.
  bool get armed =>
      enabled &&
      (_status?.notificationsGranted ?? false) &&
      (_status?.scheduled ?? false);

  DateTime? get nextAt => _status?.nextAt;
  String? get nextPrayer => _status?.nextPrayer;
  bool get playing => _status?.playing ?? false;
  bool get dndAccess => _status?.dndAccess ?? false;

  /// مسار الصوت اللي شغال دلوقتي (مش معرّفه، المسار اللي أندرويد بيفتحه).
  String? get playingVoice => _status?.playingVoice;

  /// بيقول هل الصوت ده هو اللي شغال دلوقتي.
  bool isVoicePlaying(AdhanVoice voice) =>
      playing && playingVoice == voice.bundledAsset;

  Future<void> load() async {
    await _refreshStatus();
    if (enabled) await _scheduleQuietly();
  }

  Future<void> refresh() async {
    await _refreshStatus();
  }

  /// تشغيل الأذان: بيطلب اللي ممكن يتطلب من جوه التطبيق، وبيوضّح اللي
  /// لازم المستخدم يفتح الإعدادات عشانه. لو حاجة ناقصة، الخيار مبيتفعّلش
  /// والنظام مبيتسجّلش فيه وعد مش حقيقي.
  Future<void> setEnabled(bool value) async {
    if (_disposed || _busy) return;
    if (!value) {
      await _disable();
      return;
    }
    _busy = true;
    _problem = null;
    _needsDndAccess = false;
    _notify();
    try {
      AdhanStatus status = await _platform.status();

      if (!status.notificationsGranted) {
        final bool granted = await _platform.requestNotifications();
        status = await _platform.status();
        if (!granted || !status.notificationsGranted) {
          _status = status;
          _needsNotifications = true;
          _needsExactAlarm = false;
          _problem = 'صلاحية الإشعارات مرفوضة. الأذان محتاج إشعار عشان تقدر '
              'تقفله بضغطة واحدة، ومن غيرها مش هيتسجّل.';
          return;
        }
        _needsNotifications = false;
      }

      if (status.exactAlarmSupported && !status.exactAlarmAllowed) {
        _status = status;
        _needsExactAlarm = true;
        _problem = 'محتاج إذن «المنبهات والتنبيهات». ده سويتش في إعدادات '
            'أندرويد مش سؤال بيظهر في التطبيق، ومن غيره النظام بيأجل الأذان '
            'أو بيرفضه.';
        return;
      }

      await _settings.setAdhanEnabled(true);
      await _schedule();
    } on AdhanException catch (error) {
      _problem = error.message;
      if (error.code == 'exact_alarm_denied') _needsExactAlarm = true;
      if (error.code == 'notifications_denied') _needsNotifications = true;
      await _refreshStatus();
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> _disable() async {
    _busy = true;
    _problem = null;
    _notify();
    try {
      await _settings.setAdhanEnabled(false);
      _status = await _platform.cancel();
      _needsExactAlarm = false;
      _needsNotifications = false;
      _needsDndAccess = false;
    } on AdhanException catch (error) {
      _problem = error.message;
      await _refreshStatus();
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// «يرن حتى لو الموبايل صامت». لو المستخدم فعّله ومفيش صلاحية عدم الإزعاج،
  /// بنفتح شاشة الصلاحية على طول: من غيرها الصامت التام هيكتم الأذان.
  Future<void> setRingThroughSilent(bool value) async {
    if (_disposed || _busy) return;
    await _settings.setAdhanRingThroughSilent(value);
    _needsDndAccess = value && !dndAccess;
    if (_needsDndAccess) {
      await _openQuietly(_platform.openDndSettings);
    }
    if (enabled) await _scheduleQuietly();
    _notify();
  }

  Future<void> playTest() => _play(voice);

  /// بيشغّل صوت معيّن للتجربة. لو هو نفسه اللي شغال، بيقفله.
  Future<void> previewVoice(AdhanVoice target) async {
    if (isVoicePlaying(target)) {
      await stopPlayback();
      return;
    }
    await _play(target);
  }

  Future<void> _play(AdhanVoice target) async {
    if (_disposed || _busy) return;
    _busy = true;
    _problem = null;
    _notify();
    try {
      _status = await _platform.playNow(target.bundledAsset);
    } on AdhanException catch (error) {
      _problem = error.message;
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// اختيار الصوت. لو الأذان متضبط، بنعيد تسجيله على طول بالصوت الجديد،
  /// عشان الأذان الجاي يبقى بالصوت اللي المستخدم شايفه قدامه.
  Future<void> selectVoice(String id) async {
    if (_disposed) return;
    if (_settings.adhanVoiceId == id) return;
    await _settings.setAdhanVoiceId(id);
    if (enabled) await _scheduleQuietly();
    _notify();
  }

  /// أذان الفجر لوحده. نفس الفكرة: إعادة تسجيل عشان الصلاة الجاية تبقى صح.
  Future<void> setFajrVoice(bool value) async {
    if (_disposed) return;
    await _settings.setAdhanFajrVoice(value);
    if (enabled) await _scheduleQuietly();
    _notify();
  }

  Future<void> stopPlayback() async {
    if (_disposed) return;
    try {
      _status = await _platform.stop();
    } on AdhanException catch (error) {
      _problem = error.message;
    }
    _notify();
  }

  Future<bool> requestNotifications() async {
    if (_disposed) return false;
    try {
      final bool granted = await _platform.requestNotifications();
      await _refreshStatus();
      if (granted) _needsNotifications = false;
      _notify();
      return granted;
    } on AdhanException catch (error) {
      _problem = error.message;
      _notify();
      return false;
    }
  }

  Future<void> openExactAlarmSettings() =>
      _openQuietly(_platform.openExactAlarmSettings);

  Future<void> openNotificationSettings() =>
      _openQuietly(_platform.openNotificationSettings);

  Future<void> openDndSettings() async {
    await _openQuietly(_platform.openDndSettings);
    await _refreshStatus();
  }

  Future<void> openBatterySettings() => _openQuietly(_platform.openBatterySettings);

  /// بيسجّل الأذانات الجاية من غير ما يقلب الشاشة لرسالة خطأ لو حاجة بسيطة
  /// حصلت؛ اللي بيهم هو الحالة اللي النظام رجّعها.
  Future<void> _schedule() async {
    final AdhanScheduleSource source = AdhanScheduleSource(
      location: _prayers.location,
      cachedTimings: _prayers.times?.timings,
      cachedDay: _clock(),
    );
    final List<AdhanSlot> slots = adhanSlotsWithVoices(
      source.slotsFrom(_clock()),
      voiceId: _settings.adhanVoiceId,
      fajrVoice: _settings.adhanFajrVoice,
    );
    if (slots.isEmpty) {
      _problem = 'مش عارفين نحسب مواقيت الصلاة على الجهاز دلوقتي، '
          'فمفيش أذان هيتسجّل.';
      return;
    }
    _status = await _platform.schedule(slots, ringThroughSilent: ringThroughSilent);
    if (!armed) {
      _problem = 'النظام رفض تسجيل الأذان، فهو مش متضبط.';
    }
  }

  Future<void> _scheduleQuietly() async {
    if (_disposed) return;
    try {
      await _schedule();
    } on AdhanException catch (error) {
      _problem = error.message;
      if (error.code == 'exact_alarm_denied') _needsExactAlarm = true;
    }
    _notify();
  }

  Future<void> _refreshStatus() async {
    if (_disposed) return;
    try {
      _status = await _platform.status();
    } on AdhanException catch (error) {
      _problem = error.message;
    }
    _notify();
  }

  Future<void> _openQuietly(Future<void> Function() open) async {
    try {
      await open();
    } catch (_) {
      // القناة مش موجودة (اختبارات) أو النظام رفض فتح الإعدادات.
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

/// إعادة تسجيل الأذانات من بره الشاشة: عند فتح التطبيق، وكل مرة المواقيت
/// بتتحدّث. لو الأذان مقفول، مفيش أي نداء للنظام أصلاً.
class AdhanRuntime {
  const AdhanRuntime._();

  static Future<void> sync({
    required SettingsStore settings,
    required PrayerController prayers,
    AdhanPlatform? platform,
    DateTime Function()? clock,
  }) async {
    if (!settings.adhanEnabled) return;
    try {
      final DateTime now = (clock ?? DateTime.now)();
      final AdhanScheduleSource source = AdhanScheduleSource(
        location: prayers.location,
        cachedTimings: prayers.times?.timings,
        cachedDay: now,
      );
      final List<AdhanSlot> slots = adhanSlotsWithVoices(
        source.slotsFrom(now),
        voiceId: settings.adhanVoiceId,
        fajrVoice: settings.adhanFajrVoice,
      );
      if (slots.isEmpty) return;
      await (platform ?? MethodChannelAdhanPlatform()).schedule(
        slots,
        ringThroughSilent: settings.adhanRingThroughSilent,
      );
    } catch (_) {
      // القناة مش موجودة (اختبارات) أو النظام رفض: الشاشة هي اللي بتقول الحقيقة.
    }
  }
}
