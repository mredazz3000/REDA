import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import '../prayer/prayer_time.dart' show formatGregorianShort;
import 'qibla_controller.dart';
import 'qibla_math.dart';
import 'qibla_platform.dart';

/// شاشة اتجاه القبلة الحقيقية: موقع + بوصلة + حساب، ورسالة صريحة في كل حالة.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key, this.platform, this.controller});

  /// الاختبارات بتبعت نسخة وهمية من طبقة الجهاز.
  final QiblaPlatform? platform;

  /// الاختبارات ممكن تبعت كنترولر جاهز بدل ما تعمل واحد.
  final QiblaController? controller;

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  late final QiblaController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? QiblaController(platform: widget.platform);
    _controller.addListener(_onChanged);
    _controller.start();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Future<void> _retry() => _controller.retry();

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'اتجاه القبلة',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: <Widget>[
          _dialCard(),
          const SizedBox(height: 16),
          ..._statusSection(),
        ],
      ),
    );
  }

  Widget _dialCard() {
    final QiblaController c = _controller;
    final double? bearing = c.bearing;
    final bool tracking = c.compassAvailable == true && c.hasHeading;
    final double? needle = bearing == null ? null : (tracking ? c.needleAngle : bearing);
    final double dialAngle = tracking ? c.dialAngle : 0;

    return RedaCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      child: Column(
        children: <Widget>[
          SizedBox(
            width: 264,
            height: 264,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Transform.rotate(
                  angle: dialAngle * math.pi / 180,
                  child: CustomPaint(
                    size: const Size.square(264),
                    painter: _DialPainter(),
                  ),
                ),
                if (needle != null)
                  Transform.rotate(
                    angle: needle * math.pi / 180,
                    child: CustomPaint(
                      size: const Size.square(264),
                      painter: const _NeedlePainter(),
                    ),
                  ),
                _dialCenter(bearing),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (bearing != null)
            Text(
              'القبلة ${bearingLabel(bearing)} من الشمال، ${compassLabel(bearing)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: RedaColors.ink, fontSize: 13, height: 1.7),
            ),
          if (bearing != null && c.distanceKm != null)
            Text(
              'المسافة للكعبة ${distanceLabel(c.distanceKm!)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.7),
            ),
          if (bearing != null && !tracking)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                c.compassAvailable == false
                    ? 'القرص مثبّت على الشمال، والسهم بيشاور على القبلة. '
                        'مالوش علاقة بحركة الموبايل لأن مفيش بوصلة شغالة.'
                    : 'مستنيين أول قراءة من البوصلة عشان السهم يبدأ يتحرك.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: RedaColors.goldDeep, fontSize: 11.5, height: 1.7),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dialCenter(double? bearing) {
    final QiblaController c = _controller;
    return Container(
      width: 116,
      height: 116,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: RedaColors.bgDeep.withValues(alpha: 0.92),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (bearing == null) ...<Widget>[
            const Icon(Icons.explore_rounded, color: RedaColors.muted, size: 26),
            const SizedBox(height: 4),
            Text(
              c.phase == QiblaPhase.loading ? 'بنحدد موقعك…' : 'مفيش قبلة',
              textAlign: TextAlign.center,
              style: const TextStyle(color: RedaColors.muted, fontSize: 10.5),
            ),
          ] else ...<Widget>[
            Text(
              bearingLabel(bearing),
              style: const TextStyle(
                color: RedaColors.goldBright,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              compassLabel(bearing),
              style: const TextStyle(color: RedaColors.muted, fontSize: 10.5),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _statusSection() {
    final QiblaController c = _controller;
    final List<Widget> widgets = <Widget>[];

    if (c.phase == QiblaPhase.loading) {
      widgets.add(const _InfoCard(
        icon: Icons.my_location_rounded,
        text: 'بنجيب موقعك عشان نحسب اتجاه الكعبة من مكانك بالظبط. '
            'الطلب ده بيحصل وقت فتح الشاشة بس.',
      ));
    }

    // تنبيهات الصلاحية والموقع.
    switch (c.phase) {
      case QiblaPhase.permissionDenied:
        widgets.add(_NoticeCard(
          icon: Icons.lock_rounded,
          title: 'صلاحية الموقع مرفوضة',
          text: c.message ?? 'من غير موقع مش بنقدر نحسب اتجاه الكعبة من مكانك.',
          actions: <Widget>[
            GoldButton(label: 'جرّب تاني واسمح بالموقع', onTap: _retry),
            SoftButton(label: 'افتح إعدادات التطبيق', onTap: c.openAppSettings),
          ],
        ));
      case QiblaPhase.permissionDeniedForever:
        widgets.add(_NoticeCard(
          icon: Icons.lock_rounded,
          title: 'صلاحية الموقع مرفوضة نهائي',
          text: c.message ?? 'لازم تسمح بالموقع من إعدادات التطبيق.',
          actions: <Widget>[
            GoldButton(label: 'افتح إعدادات التطبيق', onTap: c.openAppSettings),
            SoftButton(label: 'جرّب تاني', onTap: _retry),
          ],
        ));
      case QiblaPhase.locationUnavailable:
        widgets.add(_NoticeCard(
          icon: Icons.location_off_rounded,
          title: 'مفيش موقع',
          text: c.message ?? 'مقدرناش نحدد موقعك. اتأكد إن GPS شغال وجرّب تاني.',
          actions: <Widget>[
            GoldButton(label: 'جرّب تاني', onTap: _retry),
            SoftButton(label: 'إعدادات الموقع', onTap: c.openLocationSettings),
          ],
        ));
      case QiblaPhase.ready:
        if (c.notice == QiblaNotice.permissionDenied ||
            c.notice == QiblaNotice.permissionDeniedForever) {
          widgets.add(_NoticeCard(
            icon: Icons.lock_rounded,
            title: 'القبلة دي من موقع محفوظ',
            text: 'صلاحية الموقع مش متاحة دلوقتي، فبنحسب من آخر موقع اتسجل على '
                'الجهاز. لو اتغيّرت مكانك، الزاوية دي مش بتاعتك.',
            actions: <Widget>[
              GoldButton(label: 'اسمح بالموقع من جديد', onTap: _retry),
              SoftButton(label: 'افتح إعدادات التطبيق', onTap: c.openAppSettings),
            ],
          ));
        } else if (c.notice == QiblaNotice.servicesDisabled) {
          widgets.add(_NoticeCard(
            icon: Icons.location_off_rounded,
            title: 'خدمات الموقع مقفولة',
            text: 'GPS مقفول من إعدادات الموبايل، فبنحسب من آخر موقع محفوظ. '
                'شغّل الموقع وجرّب تاني عشان نحدّث الإحداثيات.',
            actions: <Widget>[
              GoldButton(label: 'إعدادات الموقع', onTap: c.openLocationSettings),
              SoftButton(label: 'جرّب تاني', onTap: _retry),
            ],
          ));
        } else if (c.notice == QiblaNotice.locationUnavailable) {
          widgets.add(_NoticeCard(
            icon: Icons.gps_off_rounded,
            title: 'مقدرناش نقرا موقع جديد',
            text: '${c.message ?? 'مفيش قراءة موقع دلوقتي.'} '
                'بنعرض القبلة من آخر موقع محفوظ.',
            actions: <Widget>[
              GoldButton(label: 'جرّب تاني', onTap: _retry),
            ],
          ));
        }
        widgets.add(_InfoCard(
          icon: Icons.place_rounded,
          text: _locationLine(),
        ));
        widgets.add(_compassCard());
      case QiblaPhase.loading:
        break;
    }

    return widgets;
  }

  String _locationLine() {
    final QiblaController c = _controller;
    final double? lat = c.latitude;
    final double? lon = c.longitude;
    if (lat == null || lon == null) return 'مفيش إحداثيات.';
    final String coords = '${arabicNumber(arabicDecimalPoint(lat.toStringAsFixed(4)))}، '
        '${arabicNumber(arabicDecimalPoint(lon.toStringAsFixed(4)))}';
    final DateTime? at = c.locationAt;
    final String when = at == null ? '' : ' · ${formatGregorianShort(at)}';
    final String accuracy = (c.accuracyMeters ?? 0) > 0
        ? ' · دقة الموقع ±${arabicNumber((c.accuracyMeters ?? 0).round())} م'
        : '';
    return 'إحداثياتك: $coords$accuracy$when';
  }

  Widget _compassCard() {
    final QiblaController c = _controller;
    if (c.compassAvailable == false) {
      return _NoticeCard(
        icon: Icons.screen_rotation_alt_rounded,
        title: 'مفيش بوصلة في الموبايل ده',
        text: c.compassProblem ??
            'الموبايل مفيهوش حسّاس بوصلة، فمفيش سهم بيتحرك مع حركتك. '
                'الزاوية فوق محسوبة من موقعك، ولو معاك بوصلة عادية استخدمها.',
      );
    }
    if (c.needsCalibration) {
      return _NoticeCard(
        icon: Icons.sync_problem_rounded,
        title: 'البوصلة محتاجة معايرة',
        text: 'قراءة البوصلة دلوقتي ${c.compassAccuracy.label}. حرّك الموبايل في '
            'الهوا على شكل رقم ٨ كام مرة، وبعّده عن أي حاجة معدنية، وبعدها '
            'القراءة هتظبط لوحدها.',
      );
    }
    return _InfoCard(
      icon: Icons.explore_rounded,
      text: 'البوصلة شغالة، دقة القراءة ${c.compassAccuracy.label}. '
          'خلي الموبايل أفقي وابعده عن المعدن، والسهم هيتابع حركتك.',
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RedaCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: RedaColors.muted, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.title,
    required this.text,
    this.actions = const <Widget>[],
  });

  final IconData icon;
  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RedaCard(
        padding: const EdgeInsets.all(16),
        borderColor: RedaColors.gold.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: RedaColors.gold, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: RedaColors.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              text,
              style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
            ),
            if (actions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              for (final Widget action in actions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: action,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// قرص البوصلة: حلقة، علامات، واتجاهات عربية.
class _DialPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.width / 2 - 2;

    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = RedaColors.gold.withValues(alpha: 0.45);
    canvas.drawCircle(center, radius, ring);
    canvas.drawCircle(
      center,
      radius - 26,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = RedaColors.gold.withValues(alpha: 0.18),
    );

    for (int i = 0; i < 72; i++) {
      final double angle = i * 5 * math.pi / 180;
      final bool major = i % 9 == 0;
      final double outer = radius - 2;
      final double inner = radius - (major ? 12 : 6);
      final Offset p1 = center + Offset(math.sin(angle), -math.cos(angle)) * outer;
      final Offset p2 = center + Offset(math.sin(angle), -math.cos(angle)) * inner;
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..strokeWidth = major ? 1.8 : 0.8
          ..color = (major ? RedaColors.gold : RedaColors.muted).withValues(alpha: major ? 0.7 : 0.35),
      );
    }

    const List<({String label, double degrees})> cardinals = <({String label, double degrees})>[
      (label: 'ش', degrees: 0),
      (label: 'ق', degrees: 90),
      (label: 'ج', degrees: 180),
      (label: 'غ', degrees: 270),
    ];
    for (final ({String label, double degrees}) item in cardinals) {
      final double angle = item.degrees * math.pi / 180;
      final Offset at = center + Offset(math.sin(angle), -math.cos(angle)) * (radius - 20);
      _text(canvas, item.label, at, item.degrees == 0 ? RedaColors.gold : RedaColors.muted, 13);
    }
  }

  void _text(Canvas canvas, String text, Offset at, Color color, double size) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size, fontFamily: kRedaFont, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  bool shouldRepaint(covariant _DialPainter oldDelegate) => false;
}

/// سهم القبلة: رأس ذهبي وذيل خفيف، لطالع لفوق (شمال القرص).
class _NeedlePainter extends CustomPainter {
  const _NeedlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double length = size.width / 2 - 34;
    // الذيل بيطلع برة الصندوق اللي في النص، عشان تعرف أي ناحية القبلة
    // وأي ناحية ظهر الموبايل من أول نظرة.
    final double tail = 74;
    canvas.drawLine(
      center,
      center + Offset(0, tail),
      Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = RedaColors.gold.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      center + Offset(0, tail),
      4,
      Paint()..color = RedaColors.gold.withValues(alpha: 0.7),
    );
    canvas.drawLine(
      center,
      center + Offset(0, -(length - 26)),
      Paint()
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..color = RedaColors.gold,
    );
    final Path head = Path()
      ..moveTo(center.dx, center.dy - length)
      ..lineTo(center.dx - 10, center.dy - length + 30)
      ..lineTo(center.dx + 10, center.dy - length + 30)
      ..close();
    canvas.drawPath(head, Paint()..color = RedaColors.goldBright);
    canvas.drawCircle(center, 5, Paint()..color = RedaColors.goldBright);
  }

  @override
  bool shouldRepaint(covariant _NeedlePainter oldDelegate) => false;
}
