import 'package:flutter/services.dart';

/// حالة منبه الفجر زي ما هي على الجهاز دلوقتي.
class FajrStatus {
  const FajrStatus({
    required this.notificationsGranted,
    required this.exactAlarmAllowed,
    required this.exactAlarmSupported,
    required this.fullScreenAllowed,
    required this.batteryUnrestricted,
    required this.enabled,
    required this.scheduled,
    this.hour,
    this.minute,
    this.nextTriggerAt,
  });

  /// صلاحية الإشعارات (أندرويد ١٣ وأعلى: إذن وقت التشغيل).
  final bool notificationsGranted;

  /// «المنبهات والتنبيهات» (أندرويد ١٢ وأعلى): مش إذن عادي، ده سويتش في الإعدادات.
  final bool exactAlarmAllowed;

  /// هل النظام بيدعم المنبهات الدقيقة أصلاً (أندرويد ١٢ وأعلى)؟
  final bool exactAlarmSupported;

  /// «إشعارات ملء الشاشة» (أندرويد ١٤ وأعلى).
  final bool fullScreenAllowed;

  /// هل التطبيق مستثنى من تحسين البطارية؟
  final bool batteryUnrestricted;

  /// هل المستخدم فعّل المنبه من جوه التطبيق؟
  final bool enabled;

  /// هل فيه منبه متسجل فعلاً في النظام دلوقتي؟ (مش مجرد نية)
  final bool scheduled;

  final int? hour;
  final int? minute;
  final DateTime? nextTriggerAt;

  bool get hasTime => hour != null && minute != null;

  String get hhmm => hasTime
      ? '${hour!.toString().padLeft(2, '0')}:${minute!.toString().padLeft(2, '0')}'
      : '';

  static FajrStatus fromMap(Object? raw) {
    if (raw is! Map) {
      return const FajrStatus(
        notificationsGranted: false,
        exactAlarmAllowed: false,
        exactAlarmSupported: true,
        fullScreenAllowed: false,
        batteryUnrestricted: false,
        enabled: false,
        scheduled: false,
      );
    }
    final Object? trigger = raw['nextTriggerAt'];
    return FajrStatus(
      notificationsGranted: raw['notificationsGranted'] == true,
      exactAlarmAllowed: raw['exactAlarmAllowed'] == true,
      exactAlarmSupported: raw['exactAlarmSupported'] != false,
      fullScreenAllowed: raw['fullScreenAllowed'] == true,
      batteryUnrestricted: raw['batteryUnrestricted'] == true,
      enabled: raw['enabled'] == true,
      scheduled: raw['scheduled'] == true,
      hour: raw['hour'] is num ? (raw['hour'] as num).toInt() : null,
      minute: raw['minute'] is num ? (raw['minute'] as num).toInt() : null,
      nextTriggerAt: trigger is num
          ? DateTime.fromMillisecondsSinceEpoch(trigger.toInt())
          : null,
    );
  }
}

/// خطأ واضح من طبقة المنبه.
class FajrException implements Exception {
  const FajrException(this.code, this.message);

  /// واحد من: exact_alarm_denied, notifications_denied, unsupported, unknown.
  final String code;
  final String message;

  @override
  String toString() => message;
}

/// كل اللي شاشة المنبه محتاجاه من أندرويد.
abstract class FajrPlatform {
  Future<FajrStatus> status();

  /// بيسجّل منبه دقيق على [hour]:[minute] في النظام.
  Future<FajrStatus> schedule({required int hour, required int minute});

  Future<FajrStatus> cancel();

  /// بيطلب صلاحية الإشعارات (أندرويد ١٣+). بيرجّع هل اتقبلت.
  Future<bool> requestNotifications();

  Future<void> openExactAlarmSettings();

  Future<void> openNotificationSettings();

  Future<void> openBatterySettings();
}

/// التنفيذ الحقيقي فوق القناة اللي في MainActivity + FajrChannel.
class MethodChannelFajrPlatform implements FajrPlatform {
  MethodChannelFajrPlatform({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('reda/fajr');

  final MethodChannel _channel;

  FajrException _error(Object error) {
    if (error is FajrException) return error;
    if (error is PlatformException) {
      return FajrException(
        error.code,
        (error.message == null || error.message!.isEmpty)
            ? 'حصل خطأ وإحنا بنضبط المنبه.'
            : error.message!,
      );
    }
    return const FajrException('unknown', 'حصل خطأ وإحنا بنضبط المنبه.');
  }

  Future<FajrStatus> _call(String method, [Map<String, Object?>? args]) async {
    try {
      final Object? result = await _channel.invokeMethod<Object?>(method, args);
      return FajrStatus.fromMap(result);
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<FajrStatus> status() => _call('status');

  @override
  Future<FajrStatus> schedule({required int hour, required int minute}) =>
      _call('schedule', <String, Object?>{'hour': hour, 'minute': minute});

  @override
  Future<FajrStatus> cancel() => _call('cancel');

  @override
  Future<bool> requestNotifications() async {
    try {
      final Object? result = await _channel.invokeMethod<Object?>('requestNotifications');
      return result == true;
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<void> openExactAlarmSettings() => _channel.invokeMethod<void>('openExactAlarmSettings');

  @override
  Future<void> openNotificationSettings() => _channel.invokeMethod<void>('openNotificationSettings');

  @override
  Future<void> openBatterySettings() => _channel.invokeMethod<void>('openBatterySettings');
}
