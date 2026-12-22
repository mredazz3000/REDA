import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// ظل مسجد في خلفية الرئيسية: قباب ومنارات وخط أفق، مرسوم بالكود بدون صور.
class MosquePainter extends CustomPainter {
  const MosquePainter({required this.color, required this.accent});

  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Paint fill = Paint()..color = color;
    final Paint gold = Paint()..color = accent;

    // خط الأرض
    canvas.drawRect(Rect.fromLTRB(0, h * 0.86, w, h), fill);

    // القبة الكبيرة
    final double cx = w * 0.5;
    final double domeW = w * 0.26;
    final double domeTop = h * 0.30;
    final Rect domeRect = Rect.fromLTRB(cx - domeW / 2, domeTop, cx + domeW / 2, h * 0.86);
    canvas.drawArc(
      Rect.fromLTRB(domeRect.left, domeRect.top, domeRect.right, domeRect.top + domeW * 1.6),
      math.pi,
      math.pi,
      true,
      fill,
    );
    canvas.drawRect(
      Rect.fromLTRB(cx - domeW / 2, domeTop + domeW * 0.7, cx + domeW / 2, h * 0.86),
      fill,
    );

    // هلال فوق القبة
    canvas.drawRect(Rect.fromLTRB(cx - 1.5, h * 0.20, cx + 1.5, domeTop + 4), fill);

    // منارتان
    for (final double dx in <double>[-1, 1]) {
      final double mx = cx + dx * w * 0.24;
      canvas.drawRect(Rect.fromLTRB(mx - 4, h * 0.26, mx + 4, h * 0.87), fill);
      canvas.drawRect(Rect.fromLTRB(mx - 7, h * 0.40, mx + 7, h * 0.44), fill);
      canvas.drawRect(Rect.fromLTRB(mx - 6, h * 0.55, mx + 6, h * 0.58), fill);
      final Path top = Path()
        ..moveTo(mx - 5, h * 0.26)
        ..lineTo(mx, h * 0.16)
        ..lineTo(mx + 5, h * 0.26)
        ..close();
      canvas.drawPath(top, fill);
    }

    // قبتان صغيرتان على الجانبين
    for (final double dx in <double>[-1, 1]) {
      final double sx = cx + dx * w * 0.40;
      final Rect small = Rect.fromLTRB(sx - w * 0.08, h * 0.62, sx + w * 0.08, h * 0.87);
      canvas.drawArc(
        Rect.fromLTRB(small.left, small.top, small.right, small.top + w * 0.10),
        math.pi,
        math.pi,
        true,
        fill,
      );
      canvas.drawRect(
        Rect.fromLTRB(small.left, small.top + w * 0.05, small.right, h * 0.87),
        fill,
      );
    }

    // نجوم
    for (final Offset star in <Offset>[
      Offset(w * 0.12, h * 0.18),
      Offset(w * 0.28, h * 0.10),
      Offset(w * 0.72, h * 0.12),
      Offset(w * 0.88, h * 0.24),
      Offset(w * 0.62, h * 0.06),
    ]) {
      canvas.drawCircle(star, 1.4, gold);
    }

    // هلال ذهبي
    final Offset moon = Offset(w * 0.83, h * 0.14);
    final double r = h * 0.055;
    final Path crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moon, radius: r)),
      Path()
        ..addOval(
          Rect.fromCircle(center: moon.translate(-r * 0.55, -r * 0.18), radius: r * 0.95),
        ),
    );
    canvas.drawPath(crescent, gold);
  }

  @override
  bool shouldRepaint(covariant MosquePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.accent != accent;
}
