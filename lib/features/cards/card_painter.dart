import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import 'card_models.dart';

/// رسّام كارت التهنئة: كل حاجة مرسومة بالكود بهوية REDA.
///
/// التصميم أصلي بالكامل: دوائر وأقواس ومربعات مدوّرة (نجمة ثمانية) وشبكة
/// معينات، كلها أشكال هندسية بسيطة بالألوان الذهبية والزمردية بتاعة التطبيق.
/// مفيش أي صورة أو زخرفة أو خط من مصدر خارجي، ومفيش أي رسم فيه أرواح.
///
/// الرسّام بيشتغل بنسبة من مقاس اللوحة، فالمعاينة على الشاشة والتصدير
/// بحجم ١٠٨٠×١٣٥٠ بيطلعوا نفس الشكل بالظبط.
class GreetingCardPainter extends CustomPainter {
  const GreetingCardPainter({required this.content});

  final CardContent content;

  static const double _aspectRatio = 4 / 5;

  @override
  void paint(Canvas canvas, Size size) {
    final double unit = math.min(size.width, size.height);
    _paintBackground(canvas, size);
    switch (content.template) {
      case CardTemplate.medallion:
        _paintMedallion(canvas, size, unit);
      case CardTemplate.arches:
        _paintArches(canvas, size, unit);
      case CardTemplate.lattice:
        _paintLattice(canvas, size, unit);
    }
    _paintFrame(canvas, size, unit);
    _paintTexts(canvas, size, unit);
  }

  void _paintBackground(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[RedaColors.bgTop, RedaColors.bg, RedaColors.bgDeep],
          stops: <double>[0, 0.55, 1],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.35),
          radius: 0.95,
          colors: <Color>[
            RedaColors.gold.withValues(alpha: 0.10),
            RedaColors.gold.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  /// إطار مزدوج بزوايا مفتوحة، زي برواز الكارت.
  void _paintFrame(Canvas canvas, Size size, double unit) {
    final double inset = unit * 0.045;
    final RRect outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2),
      Radius.circular(unit * 0.055),
    );
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, unit * 0.0045)
        ..color = RedaColors.gold.withValues(alpha: 0.55),
    );
    final double innerInset = inset + unit * 0.018;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          innerInset,
          innerInset,
          size.width - innerInset * 2,
          size.height - innerInset * 2,
        ),
        Radius.circular(unit * 0.04),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, unit * 0.0018)
        ..color = RedaColors.gold.withValues(alpha: 0.22),
    );

    // أربع علامات ذهبية صغيرة عند الزوايا.
    final Paint tick = Paint()
      ..strokeWidth = math.max(1, unit * 0.004)
      ..strokeCap = StrokeCap.round
      ..color = RedaColors.goldBright.withValues(alpha: 0.75);
    final double t = unit * 0.055;
    final List<Offset> corners = <Offset>[
      Offset(inset, inset),
      Offset(size.width - inset, inset),
      Offset(inset, size.height - inset),
      Offset(size.width - inset, size.height - inset),
    ];
    for (final Offset corner in corners) {
      final double sx = corner.dx < size.width / 2 ? 1 : -1;
      final double sy = corner.dy < size.height / 2 ? 1 : -1;
      canvas.drawLine(corner, corner.translate(t * sx, 0), tick);
      canvas.drawLine(corner, corner.translate(0, t * sy), tick);
    }
  }

  /// نجمة ثمانية: مربعان متساويان أحدهما مدوّر ٤٥ درجة.
  Path _starPath(Offset center, double radius) {
    Path star = Path();
    for (int square = 0; square < 2; square++) {
      final double rotation = math.pi / 4 * square;
      for (int corner = 0; corner < 4; corner++) {
        final double angle = rotation + math.pi / 2 * corner - math.pi / 4;
        final Offset point = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        if (corner == 0) {
          star.moveTo(point.dx, point.dy);
        } else {
          star.lineTo(point.dx, point.dy);
        }
      }
      star.close();
    }
    return star;
  }

  void _paintMedallion(Canvas canvas, Size size, double unit) {
    final Offset center = Offset(size.width / 2, size.height * 0.32);
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, unit * 0.0035)
      ..color = RedaColors.gold.withValues(alpha: 0.55);
    canvas.drawCircle(center, unit * 0.165, ring);
    canvas.drawCircle(
      center,
      unit * 0.145,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, unit * 0.0016)
        ..color = RedaColors.gold.withValues(alpha: 0.28),
    );
    canvas.drawPath(
      _starPath(center, unit * 0.095),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, unit * 0.0028)
        ..color = RedaColors.goldBright.withValues(alpha: 0.85),
    );
    canvas.drawCircle(
      center,
      unit * 0.018,
      Paint()..color = RedaColors.goldBright.withValues(alpha: 0.9),
    );
    // أربع نقاط صغيرة على محيط الدايرة.
    final Paint dot = Paint()..color = RedaColors.gold.withValues(alpha: 0.6);
    for (int i = 0; i < 4; i++) {
      final double angle = math.pi / 2 * i;
      canvas.drawCircle(
        Offset(
          center.dx + unit * 0.165 * math.cos(angle),
          center.dy + unit * 0.165 * math.sin(angle),
        ),
        unit * 0.008,
        dot,
      );
    }
  }

  void _paintArches(Canvas canvas, Size size, double unit) {
    final Offset base = Offset(size.width / 2, size.height * 0.40);
    for (int i = 0; i < 4; i++) {
      final double radius = unit * (0.34 - i * 0.055);
      canvas.drawArc(
        Rect.fromCircle(center: base, radius: radius),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.8, unit * (i == 0 ? 0.0035 : 0.0018))
          ..color = RedaColors.gold.withValues(alpha: i == 0 ? 0.5 : 0.26 - i * 0.04),
      );
    }
    canvas.drawLine(
      Offset(base.dx - unit * 0.34, base.dy),
      Offset(base.dx + unit * 0.34, base.dy),
      Paint()
        ..strokeWidth = math.max(1, unit * 0.0025)
        ..color = RedaColors.gold.withValues(alpha: 0.45),
    );
    final Paint dot = Paint()..color = RedaColors.goldBright.withValues(alpha: 0.75);
    for (int i = -3; i <= 3; i++) {
      canvas.drawCircle(
        Offset(base.dx + i * unit * 0.075, base.dy + unit * 0.032),
        unit * (i == 0 ? 0.011 : 0.006),
        dot,
      );
    }
  }

  void _paintLattice(Canvas canvas, Size size, double unit) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, unit * 0.0016)
      ..color = RedaColors.gold.withValues(alpha: 0.10);
    final double step = unit * 0.115;
    int row = 0;
    for (double y = step * 0.7; y < size.height; y += step * 0.86) {
      final double offset = row.isEven ? 0 : step / 2;
      for (double x = offset + step * 0.5; x < size.width; x += step) {
        canvas.drawPath(_starPath(Offset(x, y), step * 0.36), paint);
      }
      row++;
    }
    // شريط ذهبي تحت الزخرفة عشان العنوان يبان.
    canvas.drawLine(
      Offset(size.width * 0.3, size.height * 0.335),
      Offset(size.width * 0.7, size.height * 0.335),
      Paint()
        ..strokeWidth = math.max(1, unit * 0.0025)
        ..color = RedaColors.gold.withValues(alpha: 0.45),
    );
  }

  void _paintTexts(Canvas canvas, Size size, double unit) {
    // العنوان: اسم المناسبة من قايمة التطبيق.
    _drawCentered(
      canvas,
      size,
      content.occasion.title,
      centerY: size.height * 0.50,
      fontSize: unit * 0.085,
      color: RedaColors.goldBright,
      weight: FontWeight.w800,
      maxWidthFactor: 0.8,
    );

    // فاصل صغير: خط + معين.
    final double dividerY = size.height * 0.575;
    final Paint line = Paint()
      ..strokeWidth = math.max(1, unit * 0.0022)
      ..color = RedaColors.gold.withValues(alpha: 0.55);
    canvas.drawLine(
      Offset(size.width * 0.36, dividerY),
      Offset(size.width * 0.44, dividerY),
      line,
    );
    canvas.drawLine(
      Offset(size.width * 0.56, dividerY),
      Offset(size.width * 0.64, dividerY),
      line,
    );
    final Offset diamond = Offset(size.width * 0.5, dividerY);
    canvas.drawPath(
      Path()
        ..moveTo(diamond.dx, diamond.dy - unit * 0.012)
        ..lineTo(diamond.dx + unit * 0.012, diamond.dy)
        ..lineTo(diamond.dx, diamond.dy + unit * 0.012)
        ..lineTo(diamond.dx - unit * 0.012, diamond.dy)
        ..close(),
      Paint()..color = RedaColors.gold.withValues(alpha: 0.8),
    );

    // رسالة المستخدم بكلامه هو.
    final String message = content.message.trim();
    if (message.isNotEmpty) {
      _drawCentered(
        canvas,
        size,
        message,
        centerY: size.height * 0.665,
        fontSize: unit * 0.046,
        color: RedaColors.ink,
        weight: FontWeight.w500,
        maxWidthFactor: 0.74,
        lineHeight: 1.75,
        maxLines: 6,
      );
    }

    // اسم اللي باعت.
    final String sender = content.sender.trim();
    if (sender.isNotEmpty) {
      _drawCentered(
        canvas,
        size,
        sender,
        centerY: size.height * 0.855,
        fontSize: unit * 0.036,
        color: RedaColors.gold.withValues(alpha: 0.9),
        weight: FontWeight.w600,
        maxWidthFactor: 0.6,
        maxLines: 1,
      );
    }

    // توقيع التطبيق.
    _drawCentered(
      canvas,
      size,
      'REDA | رضا',
      centerY: size.height * 0.925,
      fontSize: unit * 0.026,
      color: RedaColors.muted.withValues(alpha: 0.85),
      weight: FontWeight.w500,
      maxWidthFactor: 0.6,
      maxLines: 1,
    );
  }

  /// بيرسم نص في وسط الكارت، و[centerY] هو مركز الكتلة النصية.
  void _drawCentered(
    Canvas canvas,
    Size size,
    String text, {
    required double centerY,
    required double fontSize,
    required Color color,
    required FontWeight weight,
    required double maxWidthFactor,
    double lineHeight = 1.4,
    int? maxLines,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: kRedaFont,
          color: color,
          fontSize: fontSize,
          fontWeight: weight,
          height: lineHeight,
        ),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    )..layout(maxWidth: size.width * maxWidthFactor);
    painter.paint(
      canvas,
      Offset((size.width - painter.width) / 2, centerY - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant GreetingCardPainter oldDelegate) =>
      oldDelegate.content.occasion.key != content.occasion.key ||
      oldDelegate.content.template != content.template ||
      oldDelegate.content.message != content.message ||
      oldDelegate.content.sender != content.sender;
}

/// نسبة أبعاد الكارت (عرض : ارتفاع).
const double kCardAspectRatio = GreetingCardPainter._aspectRatio;
