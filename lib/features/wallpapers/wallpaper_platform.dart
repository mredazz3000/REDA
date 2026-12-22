import 'dart:typed_data';

import 'package:flutter/services.dart';

/// خطأ في حفظ الخلفية، بكود ورسالة مفهومة.
class WallpaperException implements Exception {
  const WallpaperException(this.code, this.message);

  /// واحد من: permission_denied, no_space, failed, unsupported.
  final String code;
  final String message;

  @override
  String toString() => message;
}

/// حفظ صورة في صور الموبايل.
abstract class WallpaperPlatform {
  /// بيرجّع مكان الصورة كما بيظهر للمستخدم (مثلاً `Pictures/REDA/...`).
  Future<String> savePng({required Uint8List bytes, required String fileName});
}

/// التنفيذ الحقيقي: MediaStore على أندرويد عن طريق قناة `reda/wallpaper`.
class MethodChannelWallpaperPlatform implements WallpaperPlatform {
  const MethodChannelWallpaperPlatform({MethodChannel? methods})
      : _methods = methods ?? const MethodChannel('reda/wallpaper');

  final MethodChannel _methods;

  @override
  Future<String> savePng({required Uint8List bytes, required String fileName}) async {
    try {
      final Object? result = await _methods.invokeMethod<Object?>('saveImage', <String, Object?>{
        'bytes': bytes,
        'fileName': fileName,
      });
      if (result is Map && result['path'] is String) return result['path'] as String;
      throw const WallpaperException('failed', 'الصورة ما اتحفظتش. جرّب تاني.');
    } on PlatformException catch (error) {
      throw WallpaperException(
        error.code,
        (error.message == null || error.message!.isEmpty)
            ? 'الصورة ما اتحفظتش. جرّب تاني.'
            : error.message!,
      );
    } on MissingPluginException {
      throw const WallpaperException(
        'unsupported',
        'الحفظ في صور الموبايل مش متاح على الجهاز ده.',
      );
    }
  }
}
