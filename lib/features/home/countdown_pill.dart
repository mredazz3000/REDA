import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../prayer/prayer_time.dart';

/// عدّاد الصلاة الجاية: الوقت المتبقي في سطر لوحده وبخط كبير.
///
/// بياخد الدقايق المتبقية من الأب، لأن الأب هو اللي بيعرف يلف لليوم اللي بعده
/// (بعد العشاء الصلاة الجاية فجر بكرة). العدّاد بينقص محليًا كل دقيقة، وبيبلّغ
/// الأب مرة واحدة لما الوقت يخلص عشان يحسب الصلاة اللي بعدها.
class CountdownPill extends StatefulWidget {
  const CountdownPill({
    super.key,
    required this.minutesLeft,
    required this.onElapsed,
    this.clock,
  });

  /// الدقايق المتبقية على وقت الصلاة، محسوبة في الأب.
  final int minutesLeft;

  /// بيتنادى مرة واحدة لما يبقى صفر، عشان الأب يجيب الصلاة اللي بعدها.
  final VoidCallback onElapsed;

  /// للاختبارات: بديل لـ DateTime.now.
  final DateTime Function()? clock;

  @override
  State<CountdownPill> createState() => _CountdownPillState();
}

class _CountdownPillState extends State<CountdownPill> {
  Timer? _timer;
  late DateTime _anchor;
  bool _fired = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _anchor = _now();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _tick());
  }

  @override
  void didUpdateWidget(covariant CountdownPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minutesLeft != widget.minutesLeft) {
      _anchor = _now();
      _fired = false;
    }
  }

  /// الدقايق المتبقية دلوقتي، ومبتنزلش تحت الصفر أبدًا.
  int get _remaining {
    final int elapsed = _now().difference(_anchor).inMinutes;
    final int left = widget.minutesLeft - elapsed;
    return left < 0 ? 0 : left;
  }

  void _tick() {
    if (!mounted) return;
    if (_remaining <= 0 && !_fired) {
      _fired = true;
      setState(() {});
      widget.onElapsed();
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int left = _remaining;
    final bool arrived = left == 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.32)),
        color: RedaColors.bgDeep.withValues(alpha: 0.40),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                arrived ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 13,
                color: RedaColors.gold,
              ),
              const SizedBox(width: 6),
              Text(
                arrived ? 'الصلاة دخلت' : 'باقي على الصلاة',
                style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            arrived ? 'الوقت دخل' : remainingText(left),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: arrived ? RedaColors.success : RedaColors.gold,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}
