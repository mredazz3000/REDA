import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'wallpaper_painter.dart';
import 'wallpaper_spec.dart';
import 'wallpaper_text.dart';

/// خطأ في تحويل الخلفية لصورة.
class WallpaperRenderException implements Exception {
  const WallpaperRenderException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// بيرسم الخلفية على صورة PNG بالحجم الكامل، بنفس الكود اللي بيرسم المعاينة.
class WallpaperRenderer {
  const WallpaperRenderer();

  /// مقاس مناسب لشاشات الموبايل الحديثة (١٠٨٠ × ٢٣٤٠).
  static const Size outputSize = Size(1080, 2340);

  Future<Uint8List> renderPng(
    WallpaperSpec spec, {
    WallpaperText? text,
    Size size = outputSize,
  }) async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder, Offset.zero & size);
    WallpaperPainter(spec: spec, text: text).paint(canvas, size);
    final ui.Picture picture = recorder.endRecording();
    try {
      final ui.Image image = await picture.toImage(size.width.round(), size.height.round());
      try {
        final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) {
          throw const WallpaperRenderException('مقدرناش نحوّل الخلفية لصورة على الجهاز ده.');
        }
        return data.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}
