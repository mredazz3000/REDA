import 'package:flutter/services.dart';

/// فتح مكان في تطبيق خرائط على الموبايل.
abstract class MapsPlatform {
  /// بيرجّع true لو اتفتح تطبيق خرائط، وfalse لو مفيش تطبيق خرائط على الجهاز.
  Future<bool> openPlace({
    required double latitude,
    required double longitude,
    required String label,
  });
}

/// التنفيذ الحقيقي: intent أندرويد على قناة `reda/maps`.
///
/// التطبيق نفسه مش بيعمل أي شبكة هنا: هو بيسلّم الإحداثيات لتطبيق الخرائط
/// الموجود على الموبايل، واللي بيفتحه المستخدم هو اللي بيقرر.
class MethodChannelMapsPlatform implements MapsPlatform {
  const MethodChannelMapsPlatform({MethodChannel? methods})
      : _methods = methods ?? const MethodChannel('reda/maps');

  final MethodChannel _methods;

  @override
  Future<bool> openPlace({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    try {
      final Object? opened = await _methods.invokeMethod<Object?>('openPlace', <String, Object?>{
        'latitude': latitude,
        'longitude': longitude,
        'label': label,
      });
      return opened == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
