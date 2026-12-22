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
///
/// الشاشة بتقول للمستخدم حاجتين مختلفين وبتفصل بينهم بوضوح:
/// ١) الزاوية بالدرجات: محسوبة من إحداثياته للكعبة، ودي رقم مظبوط.
/// ٢) اتجاه الموبايل: جاي من حساس البوصلة، وده اللي ممكن يبقى غلط. لما
///    الحساس يقول إن قراءته ضعيفة، الشاشة بتقول كده ومابتقدّمش السهم كحقيقة.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key, this.platform, this.controller});

  /// الاختبارات بتبعت نسخة وهمية من طبقة الجهاز.
  final QiblaPlatform? platform;

  /// الاختبارات ممكن تبعت كنترولر جاهز بدل ما تعمل واحد.
  final QiblaController? controller;

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> with WidgetsBindingObserver {
  late final QiblaController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? QiblaController(platform: widget.platform);
    _controller.addListener(_onChanged);
    _controller.start();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // المستخدم ممكن يكون رجع من إعدادات الموبايل (سمح بالموقع) أو يكون اتحرّك
    // من مكانه، فبنحدّث الإحداثيات لو قديمة.
    if (state == AppLifecycleState.resumed) _controller.refreshIfStale();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    final bool aligned = c.isAligned;
    final bool trusted = c.directionTrusted;

    // السهم بيترسم كامل لما الاتجاه يبقى محسوب من غير بوصلة (بيشاور على
    // الزاوية من الشمال، ودي حقيقة)، ومتقطّع لما البوصلة شغالة بدقة ضعيفة.
    final bool solidNeedle = !tracking || trusted;

    return RedaCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      borderColor: aligned ? RedaColors.success.withValues(alpha: 0.45) : null,
      child: Column(
        children: <Widget>[
          SizedBox(
            width: 288,
            height: 288,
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
                      painter: _NeedlePainter(solid: solidNeedle, aligned: aligned),
                    ),
                  ),
                _dialCenter(bearing, aligned: aligned),
                // العلامة الثابتة فوق القرص: دي ناحية الموبايل. المستخدم بيلف
                // الموبايل لحد ما السهم الذهبي يطلع عليها.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: CustomPaint(
                      size: const Size(24, 12),
                      painter: _MarkerPainter(
                        color: aligned
                            ? RedaColors.success
                            : (bearing == null ? RedaColors.muted : RedaColors.goldBright),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (bearing != null)
            Text(
              'القبلة ${bearingLabel(bearing)} من الشمال، ${compassLabel(bearing)}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: RedaColors.ink,
                fontSize: 14,
                height: 1.7,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (bearing != null && c.distanceKm != null)
            Text(
              'المسافة للكعبة ${distanceLabel(c.distanceKm!)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.7),
            ),
          if (bearing != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _directionBanner(),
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

  /// السطر اللي بيقول للمستخدم إيه اللي يعمله دلوقتي بالظبط.
  Widget _directionBanner() {
    final QiblaController c = _controller;
    if (c.compassAvailable == false) return const SizedBox.shrink();
    if (!c.hasHeading) {
      return const _Banner(
        icon: Icons.explore_rounded,
        tone: _BannerTone.hint,
        title: 'مستنيين أول قراءة من البوصلة',
        text: 'ثانية واحدة والسهم هيبدأ يتحرك مع الموبايل.',
      );
    }
    if (!c.directionTrusted) {
      return const _Banner(
        icon: Icons.warning_amber_rounded,
        tone: _BannerTone.warn,
        title: 'الاتجاه تقديري دلوقتي',
        text: 'الرقم اللي فوق محسوب من موقعك ومظبوط، بس اتجاه الموبايل نفسه مش '
            'موثوق، فالسهم ممكن يبقى غلط. ابعّد عن أي حاجة معدنية وحرّك '
            'الموبايل على شكل رقم ٨، وبعدها ابص على السهم تاني.',
      );
    }
    if (c.isAligned) {
      return const _Banner(
        icon: Icons.check_circle_rounded,
        tone: _BannerTone.good,
        title: 'أنت متجه على القبلة',
        text: 'فضل على الاتجاه ده. السهم الذهبي واقف على العلامة اللي فوق القرص.',
      );
    }
    final double? turn = c.turnAngle;
    final int degrees = turn == null ? 0 : turn.abs().round();
    final String title;
    if (degrees < 1) {
      title = 'قرّب كده';
    } else {
      title = 'لف الموبايل ${arabicNumber(degrees)}° ناحية ${(turn ?? 0) > 0 ? 'اليمين' : 'اليسار'}';
    }
    return _Banner(
      icon: Icons.rotate_right_rounded,
      tone: _BannerTone.hint,
      title: title,
      text: 'لف بالراحة لحد ما السهم الذهبي يطلع لفوق ويقف على العلامة.',
    );
  }

  Widget _dialCenter(double? bearing, {required bool aligned}) {
    final QiblaController c = _controller;
    return Container(
      width: 116,
      height: 116,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: RedaColors.bgDeep.withValues(alpha: 0.92),
        border: Border.all(
          color: aligned
              ? RedaColors.success.withValues(alpha: 0.75)
              : RedaColors.gold.withValues(alpha: 0.35),
        ),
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
        // دقة البوصلة جنب السهم، مش مخبّية تحت خالص.
        widgets.add(_compassCard());
        widgets.add(_InfoCard(
          icon: Icons.place_rounded,
          text: _locationLine(),
        ));
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 2),
          child: SoftButton(
            label: c.isRefreshing ? 'بنجيب موقعك من جديد…' : 'حدّث موقعي',
            icon: Icons.my_location_rounded,
            expand: true,
            onTap: c.isRefreshing ? null : c.refreshLocation,
          ),
        ));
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
    switch (c.compassAccuracy) {
      case CompassAccuracy.high:
        // القراءة كويسة: مفيش حاجة مطلوبة من المستخدم، فمفيش تعليمات هنا.
        return const _InfoCard(
          icon: Icons.explore_rounded,
          text: 'البوصلة شغالة، دقة القراءة دقيقة.',
        );
      case CompassAccuracy.medium:
        return const _InfoCard(
          icon: Icons.explore_rounded,
          text: 'البوصلة شغالة، دقة القراءة مقبولة. لو حسّيت إن السهم بيلف '
              'لوحده، حرّك الموبايل على شكل رقم ٨ وابعده عن المعدن.',
        );
      case CompassAccuracy.low:
        return const _NoticeCard(
          icon: Icons.sync_problem_rounded,
          title: 'البوصلة محتاجة معايرة',
          text: 'قراءة البوصلة دلوقتي ضعيفة، والاتجاه اللي بيوريه السهم ممكن '
              'يبقى غلط بدرجات. ابعّد عن أي حاجة معدنية (حديد، سماعات، تابلوه '
              'عربية) وحرّك الموبايل في الهوا على شكل رقم ٨ كام مرة، والقراءة '
              'هتظبط لوحدها.',
        );
      case CompassAccuracy.unreliable:
        return const _NoticeCard(
          icon: Icons.sync_problem_rounded,
          title: 'قراءة البوصلة مش موثوقة',
          text: 'الحساس نفسه مش واثق في القراءة دلوقتي. السهم اللي بتشوفه '
              'تقديري، ومتقيسش عليه. ابعّد عن المعدن وحرّك الموبايل على شكل '
              'رقم ٨، ولو فضلت كده اقفل الشاشة وافتحها تاني: القفل والفتح '
              'بيوقف قراءة الحساس ويرجع يشغّلها من جديد، وده اللي بيعيد '
              'المعايرة التلقائية اللي بيعملها أندرويد.',
        );
      case CompassAccuracy.unknown:
        return const _NoticeCard(
          icon: Icons.hourglass_empty_rounded,
          title: 'لسه مفيش قراءة دقيقة',
          text: 'مستنيين الحساس يبعت أول قراءة موثوقة، والاتجاه اللي بتشوفه '
              'دلوقتي تقديري. لو الحالة دي فضلت، اقفل الشاشة وافتحها تاني '
              'عشان نقرا من الحساس من جديد.',
        );
    }
  }
}

enum _BannerTone { good, warn, hint }

/// شريط الحالة اللي بيقول للمستخدم إيه اللي يعمله دلوقتي.
class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.tone,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final _BannerTone tone;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final Color accent = switch (tone) {
      _BannerTone.good => RedaColors.success,
      _BannerTone.warn => RedaColors.goldBright,
      _BannerTone.hint => RedaColors.muted,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: tone == _BannerTone.good ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, color: accent, size: 17),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: tone == _BannerTone.good ? RedaColors.success : RedaColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: const TextStyle(color: RedaColors.muted, fontSize: 11.5, height: 1.75),
          ),
        ],
      ),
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

/// العلامة الثابتة اللي فوق القرص: ناحية الموبايل اللي المفروض تروح للكعبة.
class _MarkerPainter extends CustomPainter {
  const _MarkerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MarkerPainter oldDelegate) => oldDelegate.color != color;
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
///
/// [solid] بيفرق بين اتجاه محسوب من غير بوصلة أو بوصلة دقيقة (خط كامل)،
/// واتجاه جاي من حساس مش موثوق (خط متقطّع وخفيف، عشان ما يبقاش ادّعاء).
class _NeedlePainter extends CustomPainter {
  const _NeedlePainter({required this.solid, required this.aligned});

  final bool solid;
  final bool aligned;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double length = size.width / 2 - 34;
    // الذيل بيطلع برة الصندوق اللي في النص، عشان تعرف أي ناحية القبلة
    // وأي ناحية ظهر الموبايل من أول نظرة.
    final double tail = 74;
    final Color color = solid
        ? (aligned ? RedaColors.success : RedaColors.gold)
        : RedaColors.muted.withValues(alpha: 0.65);

    _line(
      canvas,
      center,
      center + Offset(0, tail),
      Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: solid ? 0.55 : 0.4),
    );
    canvas.drawCircle(
      center + Offset(0, tail),
      4,
      Paint()..color = color.withValues(alpha: solid ? 0.7 : 0.45),
    );
    _line(
      canvas,
      center,
      center + Offset(0, -(length - 26)),
      Paint()
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    final Path head = Path()
      ..moveTo(center.dx, center.dy - length)
      ..lineTo(center.dx - 10, center.dy - length + 30)
      ..lineTo(center.dx + 10, center.dy - length + 30)
      ..close();
    canvas.drawPath(
      head,
      Paint()..color = solid ? (aligned ? RedaColors.success : RedaColors.goldBright) : color,
    );
    canvas.drawCircle(
      center,
      5,
      Paint()..color = solid ? (aligned ? RedaColors.success : RedaColors.goldBright) : color,
    );
  }

  /// خط عادي أو متقطّع حسب ثقة الاتجاه.
  void _line(Canvas canvas, Offset from, Offset to, Paint paint) {
    if (solid) {
      canvas.drawLine(from, to, paint);
      return;
    }
    const double dash = 9;
    const double gap = 7;
    final double total = (to - from).distance;
    if (total <= 0) return;
    final Offset step = (to - from) / total;
    double travelled = 0;
    while (travelled < total) {
      final double end = math.min(travelled + dash, total);
      canvas.drawLine(from + step * travelled, from + step * end, paint);
      travelled = end + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _NeedlePainter oldDelegate) =>
      oldDelegate.solid != solid || oldDelegate.aligned != aligned;
}
