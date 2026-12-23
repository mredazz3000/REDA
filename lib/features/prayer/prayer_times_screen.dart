import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import 'city_clock.dart';
import 'prayer_controller.dart';
import 'prayer_models.dart';
import 'prayer_time.dart';

/// Full daily prayer times for the location selected in Settings.
///
/// المواقيت اللي بتتعرض هي مواقيت المدينة المختارة، فالصلاة الجاية والعد
/// التنازلي والتاريخ بيتحسبوا من ساعة المدينة نفسها (city_clock.dart)، مش من
/// ساعة الموبايل. لو الموبايل في توقيت تاني، الأرقام تفضل مطابقة للمواقيت.
class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key, required this.prayers, this.clock});

  final PrayerController prayers;

  /// للاختبارات: بديل لـ DateTime.now.
  final DateTime Function()? clock;

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  Timer? _tick;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    // الشاشة مفتوحة: كل دقيقة بتعيد الحساب عشان العد التنازلي ما يجمّدش.
    _tick = Timer.periodic(const Duration(minutes: 1), (Timer timer) {
      if (!mounted) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.prayers,
      builder: (BuildContext context, _) {
        final PrayerTimes? times = widget.prayers.times;
        final DateTime now = _now();
        final String? zone = widget.prayers.location.timeZone;
        final DateTime cityNow = inCityClock(now, zone);
        final NextPrayer? next = times == null
            ? null
            : nextPrayer(
                times.timings,
                nowMinutes: cityNow.hour * 60 + cityNow.minute + cityNow.second / 60,
              );
        return RedaPage(
          title: 'مواقيت الصلاة',
          subtitle: times?.city ?? widget.prayers.location.displayName,
          actions: <Widget>[
            IconButton(
              tooltip: 'تحديث',
              onPressed: () => widget.prayers.refresh(),
              icon: const Icon(Icons.refresh_rounded, color: RedaColors.gold),
            ),
          ],
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: <Widget>[
              if (times != null)
                RedaCard(
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFF11402F), RedaColors.card],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        times.hijri,
                        style: const TextStyle(
                          color: RedaColors.gold,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formatGregorianArabic(cityToday(zone, now)),
                        style: const TextStyle(color: RedaColors.muted, fontSize: 12.5),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'طريقة الحساب: ${times.methodName}',
                        style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
                      ),
                      if (widget.prayers.fromCache) ...<Widget>[
                        const SizedBox(height: 5),
                        const Text(
                          'الأوقات دي مخبأة على الجهاز لنفس المدينة.',
                          style: TextStyle(color: RedaColors.gold, fontSize: 11.5),
                        ),
                      ],
                      if (next != null) ...<Widget>[
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.schedule_rounded, size: 15, color: RedaColors.gold),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'الصلاة الجاية: ${next.name} · ${to12Hour(next.time)} · ${countdownText(next.minutesLeft)}',
                                style: const TextStyle(
                                  color: RedaColors.ink,
                                  fontSize: 13,
                                  height: 1.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              if (widget.prayers.error != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: RedaColors.dangerBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: RedaColors.danger.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.prayers.error!,
                        style: const TextStyle(color: RedaColors.danger, fontSize: 13, height: 1.7),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => widget.prayers.refresh(),
                          style: TextButton.styleFrom(foregroundColor: RedaColors.gold),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('جرّب تاني', style: TextStyle(fontSize: 13)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (times == null && widget.prayers.error == null) ...<Widget>[
                const SizedBox(height: 40),
                const Center(child: CircularProgressIndicator(color: RedaColors.gold)),
              ],
              if (times != null) ...<Widget>[
                const SizedBox(height: 18),
                ...kPrayers.map((({String key, String name}) prayer) {
                  final bool isNext = next?.key == prayer.key;
                  final bool isSunrise = prayer.key == 'Sunrise';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                      decoration: BoxDecoration(
                        color: isNext ? RedaColors.greenDeep : RedaColors.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isNext
                              ? RedaColors.gold.withValues(alpha: 0.55)
                              : RedaColors.gold.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            prayerIcon(prayer.key),
                            size: 20,
                            color: isNext ? RedaColors.gold : RedaColors.muted,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              prayer.name,
                              style: TextStyle(
                                color: isNext ? RedaColors.gold : RedaColors.ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            to12Hour(times.timings[prayer.key] ?? '--:--'),
                            style: TextStyle(
                              color: isNext ? RedaColors.ink : RedaColors.muted,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (isSunrise) ...<Widget>[
                            const SizedBox(width: 8),
                            const Text(
                              'مش صلاة',
                              style: TextStyle(color: RedaColors.goldDeep, fontSize: 10.5),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                const Text(
                  'الشروق بيظهر بوقته في الجدول، بس هو مش صلاة، فمش بيظهر كـ«الصلاة الجاية».',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: RedaColors.muted, fontSize: 11.5, height: 1.8),
                ),
                const SizedBox(height: 10),
                Text(
                  widget.prayers.fromCache
                      ? 'آخر مواقيت محفوظة لـ ${times.city}'
                      : 'الطريقة: ${times.methodName} · المصدر: Aladhan API',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: RedaColors.muted.withValues(alpha: 0.8),
                    fontSize: 11,
                  ),
                ),
                if (widget.prayers.updatedAt != null && !widget.prayers.fromCache)
                  Text(
                    'آخر تحديث من الشبكة: ${_timeOf(widget.prayers.updatedAt!)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: RedaColors.muted.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _timeOf(DateTime value) {
    final String hh = value.hour.toString().padLeft(2, '0');
    final String mm = value.minute.toString().padLeft(2, '0');
    return to12Hour('$hh:$mm');
  }
}
