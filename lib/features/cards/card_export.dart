import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'card_models.dart';
import 'card_painter.dart';

/// حصلت مشكلة وإحنا بنصدّر الكارت.
class CardExportException implements Exception {
  const CardExportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// مقاس الصورة اللي بتتصدّر: ١٠٨٠×١٣٥٠ (نسبة ٤:٥).
const int kCardExportWidth = 1080;
const int kCardExportHeight = 1350;

/// بيرسم الكارت كصورة PNG على الجهاز نفسه.
///
/// الرسم بيتم بالكود في ذاكرة التطبيق (Canvas + PictureRecorder)، من غير أي
/// شبكة ولا خدمة صور خارجية، فالصورة بتطلع من نفس الرسّام اللي بتشوفه في
/// المعاينة بالظبط.
Future<Uint8List> renderCardPng(
  CardContent content, {
  int width = kCardExportWidth,
  int height = kCardExportHeight,
}) async {
  if (width <= 0 || height <= 0) {
    throw const CardExportException('مقاس الصورة مش صح.');
  }
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Rect bounds = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  final Canvas canvas = Canvas(recorder, bounds);
  GreetingCardPainter(content: content).paint(canvas, bounds.size);
  final ui.Picture picture = recorder.endRecording();
  try {
    final ui.Image image = await picture.toImage(width, height);
    try {
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw const CardExportException('مش قادرين نحوّل الكارت لصورة على الجهاز ده.');
      }
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

/// اسم ملف الصورة: `reda-card-eid-fitr.png`.
String cardFileName(CardContent content) => 'reda-card-${content.occasion.key}.png';

/// بيوصّل صورة الكارت لشاشة المشاركة بتاعة أندرويد (واتساب، تليجرام، ...).
///
/// الشاشة بتاخد كائن من النوع ده عشان الاختبارات تستبدله بنسخة وهمية من غير
/// ما تفتح شاشة مشاركة حقيقية.
abstract class CardSharer {
  Future<void> shareImage(
    Uint8List bytes, {
    required String fileName,
    String? text,
  });
}

/// النسخة الحقيقية: بتكتب الصورة في مجلد مؤقت جوه التطبيق وبتفتح شيت المشاركة.
class SystemCardSharer implements CardSharer {
  const SystemCardSharer();

  @override
  Future<void> shareImage(
    Uint8List bytes, {
    required String fileName,
    String? text,
  }) async {
    final Directory dir = await getTemporaryDirectory();
    final File file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'image/png')],
        text: text,
      ),
    );
  }
}
