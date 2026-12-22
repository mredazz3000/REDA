import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import '../prayer/prayer_controller.dart';
import '../prayer/prayer_time.dart' show formatGregorianShort;
import 'ramadan_logic.dart';

/// قسم رمضان.
///
/// الشاشة دي بتقول الحقيقة في كل حالة: قبل رمضان بتعدّ الأيام وتقول التاريخ،
/// وجوه رمضان بتعرض اليوم وأوقات السحور والإفطار من مواقيت التطبيق نفسها،
/// وبعد رمضان بتعدّ لللي جاي. لو المواقيت مش متاحة بتقول كده بدل ما تخترع وقت.
class RamadanScreen extends StatelessWidget {
  const RamadanScreen({super.key, required this.prayers, this.today});

  final PrayerController prayers;

  /// النهاردة. الاختبارات بتبعت تاريخ ثابت.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final DateTime day = today ?? DateTime.now();
    final RamadanStatus? status = ramadanStatus(day);

    return RedaPage(
      title: 'رمضان',
      subtitle: 'الشهر الكريم',
      child: status == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'مش قادرين نحسب تاريخ رمضان للنهاردة، لأن التاريخ برّه مدى التقويم.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: RedaColors.muted, fontSize: 13, height: 1.9),
                ),
              ),
            )
          : AnimatedBuilder(
              animation: prayers,
              builder: (BuildContext context, _) => ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                children: <Widget>[
                  _HeroCard(status: status),
                  const SizedBox(height: 16),
                  if (status.phase == RamadanPhase.during) ...<Widget>[
                    _FastingCard(prayers: prayers, status: status),
                    const SizedBox(height: 14),
                    if (status.isLastTenNights)
                      _LastTenCard(status: status),
                    if (status.isLastTenNights) const SizedBox(height: 14),
                  ],
                  _PhaseCard(status: status),
                  const SizedBox(height: 16),
                  const _SourceNote(),
                ],
              ),
            ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.status});

  final RamadanStatus status;

  @override
  Widget build(BuildContext context) {
    final String big;
    final String small;
    switch (status.phase) {
      case RamadanPhase.during:
        big = 'اليوم ${arabicNumber(status.dayOfRamadan!)} من رمضان';
        small = status.daysLeftInRamadan == 0
            ? 'النهاردة آخر يوم في الشهر'
            : '${daysLeftText(status.daysLeftInRamadan!)} من الشهر';
      case RamadanPhase.before:
        big = daysLeftText(status.daysUntilRamadan!);
        small = 'على أول يوم في رمضان';
      case RamadanPhase.after:
        big = daysLeftText(status.daysUntilNextRamadan ?? 0);
        small = 'على رمضان اللي جاي';
    }

    return RedaCard(
      key: const ValueKey<String>('ramadanHero'),
      borderColor: RedaColors.gold.withValues(alpha: 0.38),
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: <Color>[Color(0xFF11402F), RedaColors.card],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.nights_stay_rounded, size: 16, color: RedaColors.gold),
              const SizedBox(width: 8),
              Text(
                'رمضان ${arabicNumber(status.ramadanStart.year)} هـ',
                style: const TextStyle(color: RedaColors.muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            big,
            key: const ValueKey<String>('ramadanCountdown'),
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            small,
            style: const TextStyle(color: RedaColors.muted, fontSize: 12.5),
          ),
          if (status.phase == RamadanPhase.during) ...<Widget>[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: status.dayOfRamadan! / status.ramadanLength,
                minHeight: 6,
                backgroundColor: RedaColors.bgDeep.withValues(alpha: 0.6),
                valueColor: const AlwaysStoppedAnimation<Color>(RedaColors.gold),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FastingCard extends StatelessWidget {
  const _FastingCard({required this.prayers, required this.status});

  final PrayerController prayers;
  final RamadanStatus status;

  @override
  Widget build(BuildContext context) {
    final ({String suhoorEnds, String iftar})? times =
        prayers.times == null ? null : fastingTimes(prayers.times!.timings);

    if (times == null) {
      return RedaCard(
        key: const ValueKey<String>('ramadanFastingUnavailable'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'أوقات السحور والإفطار',
              style: TextStyle(
                color: RedaColors.ink,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              prayers.error ?? 'المواقيت لسه ما وصلتش. أوقات السحور والإفطار بتتحسب من مواقيت الفجر والمغرب.',
              style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.9),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => prayers.refresh(),
                style: TextButton.styleFrom(foregroundColor: RedaColors.gold),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('جرّب تاني', style: TextStyle(fontSize: 13)),
              ),
            ),
          ],
        ),
      );
    }

    return RedaCard(
      key: const ValueKey<String>('ramadanFasting'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'أوقات النهاردة',
            style: TextStyle(
              color: RedaColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _TimeBox(
                  label: 'السحور لحد',
                  time: times.suhoorEnds,
                  icon: Icons.nightlight_round,
                  valueKey: 'ramadanSuhoor',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TimeBox(
                  label: 'الإفطار',
                  time: times.iftar,
                  icon: Icons.wb_twilight_rounded,
                  valueKey: 'ramadanIftar',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'السحور بينتهي بوقت الفجر، والإفطار هو وقت المغرب، من نفس مواقيت '
            'الصلاة اللي في التطبيق (القاهرة).',
            style: TextStyle(
              color: RedaColors.muted.withValues(alpha: 0.9),
              fontSize: 11.5,
              height: 1.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({
    required this.label,
    required this.time,
    required this.icon,
    required this.valueKey,
  });

  final String label;
  final String time;
  final IconData icon;
  final String valueKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: RedaColors.bgDeep.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 17, color: RedaColors.gold),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
          ),
          const SizedBox(height: 4),
          Text(
            time,
            key: ValueKey<String>(valueKey),
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LastTenCard extends StatelessWidget {
  const _LastTenCard({required this.status});

  final RamadanStatus status;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      key: const ValueKey<String>('ramadanLastTen'),
      borderColor: RedaColors.gold.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.auto_awesome_rounded, size: 16, color: RedaColors.gold),
              const SizedBox(width: 8),
              const Text(
                'العشر الأواخر',
                style: TextStyle(
                  color: RedaColors.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            status.isOddNight
                ? 'الليلة ليلة وترية (${arabicNumber(status.dayOfRamadan!)})، وهي من الليالي اللي بيتحرّى فيها ليلة القدر.'
                : 'إحنا في العشر الأواخر من رمضان، والليالي الوترية فيها هي اللي بيتحرّى فيها ليلة القدر.',
            style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.9),
          ),
        ],
      ),
    );
  }
}

class _PhaseCard extends StatelessWidget {
  const _PhaseCard({required this.status});

  final RamadanStatus status;

  @override
  Widget build(BuildContext context) {
    final String title;
    final List<String> lines = <String>[];
    switch (status.phase) {
      case RamadanPhase.during:
        title = 'عن الشهر';
        lines.add('أول يوم: ${formatGregorianShort(status.ramadanStart)}');
        lines.add('آخر يوم: ${formatGregorianShort(status.ramadanEnd)}');
        lines.add('عدد أيام الشهر: ${arabicNumber(status.ramadanLength)} يوم');
      case RamadanPhase.before:
        title = 'رمضان الجاي';
        lines.add('أول يوم: ${formatGregorianShort(status.ramadanStart)}');
        lines.add('${arabicNumber(status.daysUntilRamadan!)} يوم على الشهر');
        if (status.isFar) {
          lines.add(
            'الشهر لسه بعيد، فأوقات السحور والإفطار مش هتظهر هنا غير لما يبدأ. '
            'مش بنعرض أوقات لشهر مش جاي.',
          );
        } else {
          lines.add('قرب الشهر، والعدّاد ده بيتحدّث كل يوم.');
        }
      case RamadanPhase.after:
        title = 'رمضان اللي فات';
        lines.add('آخر يوم فيه: ${formatGregorianShort(status.ramadanEnd)}');
        if (status.nextRamadanStart != null) {
          lines.add('رمضان اللي جاي: ${formatGregorianShort(status.nextRamadanStart!)}');
        }
    }

    return RedaCard(
      key: const ValueKey<String>('ramadanPhase'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ...lines.map(
            (String line) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                line,
                style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceNote extends StatelessWidget {
  const _SourceNote();

  @override
  Widget build(BuildContext context) {
    return Text(
      'تواريخ رمضان بتقويم أم القرى، وممكن تختلف يوم عن رؤية الهلال في مصر. '
      'أوقات السحور والإفطار هي مواقيت الفجر والمغرب بتاعة التطبيق.',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: RedaColors.muted.withValues(alpha: 0.85),
        fontSize: 11,
        height: 1.9,
      ),
    );
  }
}
