import 'dart:math' as math;
import 'dart:ui' show PathOperation;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import 'wallpaper_spec.dart';
import 'wallpaper_text.dart';

/// بيرسم خلفية واحدة على أي مقاس، بنفس النتيجة في المعاينة وفي الصورة المحفوظة.
///
/// كل حاجة هنا أشكال مرسومة بالكود (خطوط، دوائر، نجوم، نصوص من ملف المصحف)،
/// مفيش أي صورة أو مورد خارجي.
class WallpaperPainter extends CustomPainter {
  const WallpaperPainter({required this.spec, this.text});

  final WallpaperSpec spec;
  final WallpaperText? text;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    _paintBackground(canvas, size);

    final double quiet = text != null && text!.isComplete ? 0.45 : 1.0;
    switch (spec.pattern) {
      case WallpaperPattern.starField:
        _paintStarField(canvas, size, quiet);
      case WallpaperPattern.mihrabArch:
        _paintMihrab(canvas, size, quiet);
      case WallpaperPattern.arabesqueRings:
        _paintRings(canvas, size, quiet);
      case WallpaperPattern.crescentNight:
        _paintCrescent(canvas, size, quiet);
      case WallpaperPattern.borderMedallion:
        _paintBorderMedallion(canvas, size, quiet);
    }

    if (text != null && text!.isComplete) _paintText(canvas, size, text!);
    _paintWordmark(canvas, size);
  }

  void _paintBackground(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[RedaColors.bgTop, RedaColors.bg, RedaColors.bgDeep],
        stops: <double>[0, 0.5, 1],
      ).createShader(rect);
    canvas.drawRect(rect, paint);

    // هالة ذهبية خفيفة في النص بتخلي الشكل هو مركز الصورة.
    final Paint glow = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          spec.accent.withValues(alpha: 0.10),
          spec.accent.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width / 2, size.height * 0.45),
        radius: size.width * 0.8,
      ));
    canvas.drawRect(rect, glow);
  }

  // ---------------------------------------------------------------- الأشكال

  void _paintStarField(Canvas canvas, Size size, double quiet) {
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.0035
      ..color = spec.accent.withValues(alpha: 0.22 * quiet);
    final Paint dot = Paint()..color = spec.accent.withValues(alpha: 0.5 * quiet);

    final double step = size.width / 4.2;
    final double radius = step * 0.52;
    int row = 0;
    for (double y = step * 0.5; y < size.height + step; y += step) {
      final double offset = row.isEven ? 0 : step / 2;
      for (double x = step * 0.5 + offset; x < size.width + step; x += step) {
        _khatam(canvas, Offset(x, y), radius, stroke);
        canvas.drawCircle(Offset(x, y), size.width * 0.004, dot);
      }
      row++;
    }
  }

  void _paintMihrab(Canvas canvas, Size size, double quiet) {
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.005
      ..color = spec.accent.withValues(alpha: 0.35 * quiet);

    final double left = size.width * 0.16;
    final double right = size.width * 0.84;
    final double bottom = size.height * 0.86;
    final double spring = size.height * 0.42;
    final double peak = size.height * 0.20;

    final Path arch = Path()
      ..moveTo(left, bottom)
      ..lineTo(left, spring)
      ..quadraticBezierTo(left, peak + (spring - peak) * 0.35, size.width / 2, peak)
      ..quadraticBezierTo(right, peak + (spring - peak) * 0.35, right, spring)
      ..lineTo(right, bottom);

    canvas.drawPath(arch, stroke);

    // محراب داخلي أضيق.
    final double inset = size.width * 0.05;
    final Path inner = Path()
      ..moveTo(left + inset, bottom)
      ..lineTo(left + inset, spring)
      ..quadraticBezierTo(
        left + inset,
        peak + (spring - peak) * 0.35 + inset * 0.4,
        size.width / 2,
        peak + inset * 0.8,
      )
      ..quadraticBezierTo(
        right - inset,
        peak + (spring - peak) * 0.35 + inset * 0.4,
        right - inset,
        spring,
      )
      ..lineTo(right - inset, bottom);
    canvas.drawPath(inner, stroke..color = spec.accent.withValues(alpha: 0.18 * quiet));

    // القنديل المعلّق.
    final Paint lamp = Paint()..color = spec.accent.withValues(alpha: 0.55 * quiet);
    final double cx = size.width / 2;
    canvas.drawLine(
      Offset(cx, peak),
      Offset(cx, size.height * 0.26),
      Paint()
        ..strokeWidth = size.width * 0.003
        ..color = spec.accent.withValues(alpha: 0.35 * quiet),
    );
    final Path body = Path()
      ..moveTo(cx - size.width * 0.028, size.height * 0.26)
      ..lineTo(cx + size.width * 0.028, size.height * 0.26)
      ..lineTo(cx + size.width * 0.016, size.height * 0.30)
      ..lineTo(cx - size.width * 0.016, size.height * 0.30)
      ..close();
    canvas.drawPath(body, lamp);

    // أرضية المحراب.
    canvas.drawLine(
      Offset(left - size.width * 0.03, bottom),
      Offset(right + size.width * 0.03, bottom),
      Paint()
        ..strokeWidth = size.width * 0.004
        ..color = spec.accent.withValues(alpha: 0.30 * quiet),
    );
  }

  void _paintRings(Canvas canvas, Size size, double quiet) {
    final Offset center = Offset(size.width / 2, size.height * 0.45);
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.0035
      ..color = spec.accent.withValues(alpha: 0.20 * quiet);

    for (int ring = 1; ring <= 5; ring++) {
      final double radius = size.width * 0.10 * ring;
      canvas.drawCircle(center, radius, stroke);
      final int petals = 8 + ring * 2;
      for (int i = 0; i < petals; i++) {
        final double angle = i * 2 * math.pi / petals + ring * 0.12;
        final Offset dot = center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
        canvas.drawCircle(
          dot,
          size.width * 0.007,
          Paint()..color = spec.accent.withValues(alpha: 0.32 * quiet),
        );
      }
    }
  }

  void _paintCrescent(Canvas canvas, Size size, double quiet) {
    final Offset center = Offset(size.width * 0.62, size.height * 0.34);
    final double radius = size.width * 0.20;
    final Path full = Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    final Path bite = Path()
      ..addOval(Rect.fromCircle(
        center: center + Offset(-radius * 0.42, -radius * 0.16),
        radius: radius * 0.88,
      ));
    final Path crescent = Path.combine(PathOperation.difference, full, bite);
    canvas.drawPath(crescent, Paint()..color = spec.accent.withValues(alpha: 0.55 * quiet));

    final Paint star = Paint()..color = spec.accent.withValues(alpha: 0.6 * quiet);
    canvas.drawPath(
      _starPath(Offset(size.width * 0.36, size.height * 0.24), size.width * 0.035, size.width * 0.014, 5),
      star,
    );
    canvas.drawPath(
      _starPath(Offset(size.width * 0.72, size.height * 0.18), size.width * 0.022, size.width * 0.009, 5),
      star,
    );
    canvas.drawPath(
      _starPath(Offset(size.width * 0.80, size.height * 0.28), size.width * 0.016, size.width * 0.006, 5),
      star,
    );

    // أفق المدينة: خط ومآذن بسيطة.
    final Paint skyline = Paint()..color = RedaColors.bgDeep.withValues(alpha: 0.75);
    final double ground = size.height * 0.58;
    canvas.drawRect(Rect.fromLTRB(0, ground, size.width, size.height), skyline);
    for (final double x in <double>[0.12, 0.28, 0.46, 0.66, 0.84]) {
      final double w = size.width * 0.055;
      final double h = size.height * 0.05;
      final double cx = size.width * x;
      canvas.drawRect(Rect.fromLTRB(cx - w / 2, ground - h, cx + w / 2, ground), skyline);
      canvas.drawRect(
        Rect.fromLTRB(cx - w * 0.10, ground - h - size.height * 0.03, cx + w * 0.10, ground - h),
        skyline,
      );
      canvas.drawCircle(
        Offset(cx, ground - h - size.height * 0.03),
        w * 0.16,
        Paint()..color = spec.accent.withValues(alpha: 0.35 * quiet),
      );
    }
  }

  void _paintBorderMedallion(Canvas canvas, Size size, double quiet) {
    final Paint frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.004
      ..color = spec.accent.withValues(alpha: 0.35 * quiet);
    final Rect outer = Rect.fromLTRB(
      size.width * 0.06,
      size.height * 0.05,
      size.width * 0.94,
      size.height * 0.95,
    );
    canvas.drawRRect(RRect.fromRectAndRadius(outer, Radius.circular(size.width * 0.05)), frame);
    canvas.drawRRect(
      RRect.fromRectAndRadius(outer.deflate(size.width * 0.018), Radius.circular(size.width * 0.04)),
      frame..color = spec.accent.withValues(alpha: 0.18 * quiet),
    );

    final Offset center = Offset(size.width / 2, size.height * 0.45);
    final double radius = size.width * 0.40;
    canvas.drawCircle(center, radius, frame..color = spec.accent.withValues(alpha: 0.22 * quiet));
    canvas.drawCircle(center, radius * 1.03, frame..color = spec.accent.withValues(alpha: 0.12 * quiet));

    for (int i = 0; i < 16; i++) {
      final double angle = i * 2 * math.pi / 16;
      final Offset dot = center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      canvas.drawCircle(dot, size.width * 0.008, Paint()..color = spec.accent.withValues(alpha: 0.4 * quiet));
    }
  }

  // ---------------------------------------------------------------- النص

  void _paintText(Canvas canvas, Size size, WallpaperText text) {
    final double maxWidth = size.width * 0.68;
    final String body = text.ayahs.join('\n');

    double fontSize = size.width * 0.055;
    final double minFontSize = size.width * 0.026;
    late TextPainter bodyPainter;
    while (true) {
      bodyPainter = TextPainter(
        text: TextSpan(
          text: body,
          style: TextStyle(
            fontFamily: kRedaFont,
            fontSize: fontSize,
            height: 2.0,
            color: RedaColors.goldBright,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout(maxWidth: maxWidth);
      if (bodyPainter.height <= size.height * 0.46 || fontSize <= minFontSize) break;
      fontSize -= size.width * 0.002;
    }

    final TextPainter namePainter = TextPainter(
      text: TextSpan(
        text: 'سورة ${text.surahName}',
        style: TextStyle(
          fontFamily: kRedaFont,
          fontSize: size.width * 0.036,
          color: spec.accent,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: maxWidth);

    final double gap = size.height * 0.018;
    final double total = namePainter.height + gap + bodyPainter.height;
    double y = size.height * 0.44 - total / 2;

    // خط ذهبي رفيع تحت اسم السورة.
    namePainter.paint(canvas, Offset((size.width - namePainter.width) / 2, y));
    y += namePainter.height + gap * 0.4;
    canvas.drawLine(
      Offset(size.width * 0.34, y),
      Offset(size.width * 0.66, y),
      Paint()
        ..strokeWidth = size.width * 0.0025
        ..color = spec.accent.withValues(alpha: 0.5),
    );
    y += gap * 0.6;
    bodyPainter.paint(canvas, Offset((size.width - bodyPainter.width) / 2, y));
  }

  void _paintWordmark(Canvas canvas, Size size) {
    final TextPainter wordmark = TextPainter(
      text: TextSpan(
        text: 'رضا',
        style: TextStyle(
          fontFamily: kRedaFont,
          fontSize: size.width * 0.032,
          color: spec.accent.withValues(alpha: 0.75),
          fontWeight: FontWeight.w700,
          letterSpacing: 3,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    wordmark.paint(
      canvas,
      Offset((size.width - wordmark.width) / 2, size.height - size.height * 0.055),
    );
  }

  // ---------------------------------------------------------------- مساعدات

  void _khatam(Canvas canvas, Offset center, double radius, Paint paint) {
    for (final double rotation in <double>[0, math.pi / 4]) {
      final Path square = Path();
      for (int i = 0; i < 4; i++) {
        final double angle = rotation + i * math.pi / 2;
        final Offset point =
            center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
        if (i == 0) {
          square.moveTo(point.dx, point.dy);
        } else {
          square.lineTo(point.dx, point.dy);
        }
      }
      square.close();
      canvas.drawPath(square, paint);
    }
  }

  Path _starPath(Offset center, double outer, double inner, int points) {
    final Path path = Path();
    for (int i = 0; i < points * 2; i++) {
      final double radius = i.isEven ? outer : inner;
      final double angle = -math.pi / 2 + i * math.pi / points;
      final Offset point = center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant WallpaperPainter oldDelegate) =>
      oldDelegate.spec.id != spec.id || oldDelegate.text != text;
}
