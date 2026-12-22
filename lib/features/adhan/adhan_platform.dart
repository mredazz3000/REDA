import 'package:flutter/services.dart';

import 'adhan_models.dart';

/// كل اللي شاشة الأذان محتاجاه من أندرويد.
abstract class AdhanPlatform {
  Future<AdhanStatus> status();

  /// بيسجّل الأذانات الجاية في النظام. بيرمي [AdhanException] لو النظام رفض.
  Future<AdhanStatus> schedule(
    List<AdhanSlot> slots, {
    required bool ringThroughSilent,
  });

  Future<AdhanStatus> cancel();

  /// بيشغّل الأذان دلوقتي بالصوت المطلوب، عشان المستخدم يسمعه قبل ما
  /// يعتمد عليه. [voiceAsset] مسار الملف جوه أصول التطبيق.
  Future<AdhanStatus> playNow(String voiceAsset);

  Future<AdhanStatus> stop();

  /// بيطلب صلاحية الإشعارات (أندرويد ١٣+). بيرجّع هل اتقبلت.
  Future<bool> requestNotifications();

  Future<void> openExactAlarmSettings();

  Future<void> openNotificationSettings();

  Future<void> openDndSettings();

  Future<void> openBatterySettings();
}

/// التنفيذ الحقيقي فوق القناة اللي في MainActivity + AdhanChannel.
class MethodChannelAdhanPlatform implements AdhanPlatform {
  MethodChannelAdhanPlatform({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('reda/adhan');

  final MethodChannel _channel;

  AdhanException _error(Object error) {
    if (error is AdhanException) return error;
    if (error is PlatformException) {
      return AdhanException(
        error.code,
        (error.message == null || error.message!.isEmpty)
            ? 'حصل خطأ وإحنا بنضبط الأذان.'
            : error.message!,
      );
    }
    return const AdhanException('unknown', 'حصل خطأ وإحنا بنضبط الأذان.');
  }

  Future<AdhanStatus> _call(String method, [Map<String, Object?>? args]) async {
    try {
      final Object? result = await _channel.invokeMethod<Object?>(method, args);
      return AdhanStatus.fromMap(result);
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<AdhanStatus> status() => _call('status');

  @override
  Future<AdhanStatus> schedule(
    List<AdhanSlot> slots, {
    required bool ringThroughSilent,
  }) =>
      _call('schedule', <String, Object?>{
        'slots': slots.map((AdhanSlot slot) => slot.toMap()).toList(),
        'ringThroughSilent': ringThroughSilent,
      });

  @override
  Future<AdhanStatus> cancel() => _call('cancel');

  @override
  Future<AdhanStatus> playNow(String voiceAsset) =>
      _call('playNow', <String, Object?>{'voice': voiceAsset});

  @override
  Future<AdhanStatus> stop() => _call('stop');

  @override
  Future<bool> requestNotifications() async {
    try {
      final Object? result =
          await _channel.invokeMethod<Object?>('requestNotifications');
      return result == true;
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<void> openExactAlarmSettings() =>
      _channel.invokeMethod<void>('openExactAlarmSettings');

  @override
  Future<void> openNotificationSettings() =>
      _channel.invokeMethod<void>('openNotificationSettings');

  @override
  Future<void> openDndSettings() => _channel.invokeMethod<void>('openDndSettings');

  @override
  Future<void> openBatterySettings() => _channel.invokeMethod<void>('openBatterySettings');
}
