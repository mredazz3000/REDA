import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import '../prayer/prayer_models.dart' show kHijriMonths;
import '../prayer/prayer_time.dart' show formatGregorianArabic, formatGregorianShort;
import 'hijri_date.dart';
import 'islamic_occasions.dart';

/// التقويم الهجري: شهر كامل بأيامه، تنقّل بين الشهور، والمناسبات.
///
/// التاريخ بيمرّ على نفس التحويل اللي بيتحقق منه في `hijri_date.dart`، واللي
/// بيعرض نفس شكل التاريخ اللي في الرئيسية (نفس دالة التنسيق)، فالاتنين ما
/// يختلفوش.
class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key, this.today});

  /// النهاردة. الاختبارات بتبعت تاريخ ثابت.
  final DateTime? today;

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  late final DateTime _today;
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    _today = widget.today ?? DateTime.now();
    final HijriDate? hijri = hijriFromDate(_today);
    _year = hijri?.year ?? 1448;
    _month = hijri?.month ?? 7;
  }

  HijriDate? get _todayHijri => hijriFromDate(_today);

  void _shift(int delta) {
    final ({int year, int month})? next = shiftHijriMonth(_year, _month, delta);
    if (next == null) return;
    setState(() {
      _year = next.year;
      _month = next.month;
    });
  }

  void _goToday() {
    final HijriDate? hijri = _todayHijri;
    if (hijri == null) return;
    setState(() {
      _year = hijri.year;
      _month = hijri.month;
    });
  }

  bool get _showingTodayMonth =>
      _todayHijri != null &&
      _todayHijri!.year == _year &&
      _todayHijri!.month == _month;

  @override
  Widget build(BuildContext context) {
    final List<DateTime> days = hijriMonthDays(_year, _month);
    final HijriDate? todayHijri = _todayHijri;
    final List<IslamicOccasion> monthOccasions = occasionsInMonth(_month);

    return RedaPage(
      title: 'التقويم الهجري',
      subtitle: 'تقويم أم القرى',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          if (todayHijri != null)
            _TodayBanner(today: _today, hijri: todayHijri),
          if (todayHijri != null) const SizedBox(height: 14),
          RedaCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(
              children: <Widget>[
                _MonthHeader(
                  year: _year,
                  month: _month,
                  firstDay: days.first,
                  lastDay: days.last,
                  onPrevious: () => _shift(-1),
                  onNext: () => _shift(1),
                  onToday: _showingTodayMonth ? null : _goToday,
                ),
                const SizedBox(height: 12),
                const _WeekdayRow(),
                const SizedBox(height: 6),
                _MonthGrid(
                  year: _year,
                  month: _month,
                  days: days,
                  today: _today,
                  onTapDay: (DateTime date, HijriDate hijri) =>
                      _showDaySheet(context, date, hijri),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (monthOccasions.isEmpty)
            RedaCard(
              child: Text(
                'مفيش مناسبات مسجّلة في ${kHijriMonths[_month - 1]}.',
                style: const TextStyle(color: RedaColors.muted, fontSize: 13),
              ),
            )
          else ...<Widget>[
            const Padding(
              padding: EdgeInsets.only(right: 4, bottom: 10),
              child: Text(
                'مناسبات الشهر',
                style: TextStyle(
                  color: RedaColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ...monthOccasions.map(
              (IslamicOccasion occasion) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _OccasionRow(occasion: occasion),
              ),
            ),
          ],
          const SizedBox(height: 16),
          const _SourceNote(),
        ],
      ),
    );
  }

  void _showDaySheet(BuildContext context, DateTime date, HijriDate hijri) {
    final List<IslamicOccasion> dayOccasions = occasionsOn(hijri.month, hijri.day);
    final NextOccasion? next = nextOccasionAfter(hijri);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: RedaColors.card,
      builder: (BuildContext context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                formatHijriWithWeekday(hijri, date),
                style: const TextStyle(
                  color: RedaColors.gold,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                formatGregorianArabic(date),
                style: const TextStyle(color: RedaColors.muted, fontSize: 13),
              ),
              if (dayOccasions.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                ...dayOccasions.map(
                  (IslamicOccasion occasion) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _occasionColor(occasion.kind),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                occasion.title,
                                style: const TextStyle(
                                  color: RedaColors.ink,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                occasion.description,
                                style: const TextStyle(
                                  color: RedaColors.muted,
                                  fontSize: 12.5,
                                  height: 1.7,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(height: 1, color: RedaColors.gold.withValues(alpha: 0.12)),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  const Icon(Icons.event_available_rounded, size: 14, color: RedaColors.goldDeep),
                  const SizedBox(width: 7),
                  Text(
                    'أقرب مناسبة بعد اليوم ده',
                    style: TextStyle(
                      color: RedaColors.muted.withValues(alpha: 0.95),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (next == null)
                const Text(
                  'مفيش مناسبة مسجّلة بعد اليوم ده في التقويم.',
                  style: TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
                )
              else ...<Widget>[
                Text(
                  next.occasion.title,
                  key: const ValueKey<String>('nextOccasionTitle'),
                  style: const TextStyle(
                    color: RedaColors.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${daysAwayText(next.daysAway)} · ${next.hijri.arabic}',
                  style: const TextStyle(color: RedaColors.gold, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  formatGregorianShort(next.date),
                  style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
                ),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('تمام', style: TextStyle(color: RedaColors.gold)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Color _occasionColor(OccasionKind kind) {
  switch (kind) {
    case OccasionKind.eid:
      return RedaColors.goldBright;
    case OccasionKind.season:
      return RedaColors.gold;
    case OccasionKind.history:
      return RedaColors.muted;
  }
}

class _TodayBanner extends StatelessWidget {
  const _TodayBanner({required this.today, required this.hijri});

  final DateTime today;
  final HijriDate hijri;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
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
              const Icon(Icons.today_rounded, size: 15, color: RedaColors.gold),
              const SizedBox(width: 8),
              Text(
                'النهاردة',
                style: TextStyle(
                  color: RedaColors.muted.withValues(alpha: 0.95),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            formatHijriWithWeekday(hijri, today),
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formatGregorianArabic(today),
            style: const TextStyle(color: RedaColors.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.year,
    required this.month,
    required this.firstDay,
    required this.lastDay,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final int year;
  final int month;
  final DateTime firstDay;
  final DateTime lastDay;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButton(
              key: const ValueKey<String>('hijriPrev'),
              tooltip: 'الشهر اللي فات',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_right_rounded, color: RedaColors.gold),
            ),
            Expanded(
              child: Column(
                children: <Widget>[
                  Text(
                    '${kHijriMonths[month - 1]} ${arabicNumber(year)} هـ',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: RedaColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatGregorianShort(firstDay)} – ${formatGregorianShort(lastDay)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: RedaColors.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey<String>('hijriNext'),
              tooltip: 'الشهر الجاي',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_left_rounded, color: RedaColors.gold),
            ),
          ],
        ),
        if (onToday != null)
          TextButton(
            key: const ValueKey<String>('hijriToday'),
            onPressed: onToday,
            style: TextButton.styleFrom(foregroundColor: RedaColors.gold),
            child: const Text('ارجع للنهاردة', style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final String label in kEgyptWeekdayShort)
          Expanded(
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: RedaColors.gold.withValues(alpha: 0.75),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.year,
    required this.month,
    required this.days,
    required this.today,
    required this.onTapDay,
  });

  final int year;
  final int month;
  final List<DateTime> days;
  final DateTime today;
  final void Function(DateTime date, HijriDate hijri) onTapDay;

  @override
  Widget build(BuildContext context) {
    final int leading = egyptWeekdayIndex(days.first);
    final List<DateTime?> cells = <DateTime?>[
      ...List<DateTime?>.filled(leading, null),
      ...days,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    final List<Widget> rows = <Widget>[];
    for (int start = 0; start < cells.length; start += 7) {
      rows.add(
        Row(
          children: <Widget>[
            for (int i = start; i < start + 7; i++)
              Expanded(
                child: cells[i] == null
                    ? const SizedBox(height: 50)
                    : _DayCell(
                        date: cells[i]!,
                        hijriDay: i - leading + 1,
                        isToday: _isSameDay(cells[i]!, today),
                        occasions: occasionsOn(month, i - leading + 1),
                        onTap: () {
                          final HijriDate hijri =
                              HijriDate(year: year, month: month, day: i - leading + 1);
                          onTapDay(cells[i]!, hijri);
                        },
                      ),
              ),
          ],
        ),
      );
    }

    return Column(key: const ValueKey<String>('hijriGrid'), children: rows);
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.hijriDay,
    required this.isToday,
    required this.occasions,
    required this.onTap,
  });

  final DateTime date;
  final int hijriDay;
  final bool isToday;
  final List<IslamicOccasion> occasions;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final OccasionKind? kind = occasions.isEmpty ? null : occasions.first.kind;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        key: ValueKey<String>('hijriDay-$hijriDay'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            color: isToday ? RedaColors.gold.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isToday
                  ? RedaColors.gold
                  : RedaColors.gold.withValues(alpha: 0.08),
              width: isToday ? 1.2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                arabicNumber(hijriDay),
                style: TextStyle(
                  color: isToday ? RedaColors.gold : RedaColors.ink,
                  fontSize: 14,
                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                arabicNumber(date.day),
                style: TextStyle(
                  color: RedaColors.muted.withValues(alpha: 0.75),
                  fontSize: 9.5,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kind == null ? Colors.transparent : _occasionColor(kind),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OccasionRow extends StatelessWidget {
  const _OccasionRow({required this.occasion});

  final IslamicOccasion occasion;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: RedaColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(top: 5),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _occasionColor(occasion.kind),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        occasion.title,
                        style: const TextStyle(
                          color: RedaColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${arabicNumber(occasion.dayLabel)} ${kHijriMonths[occasion.month - 1]}',
                      style: const TextStyle(color: RedaColors.gold, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  occasion.description,
                  style: const TextStyle(
                    color: RedaColors.muted,
                    fontSize: 12,
                    height: 1.7,
                  ),
                ),
              ],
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
      'التقويم بيستخدم أم القرى (HJCoSA)، وهو نفس التقويم اللي بيجي منه التاريخ '
      'الهجري في الرئيسية، فالاثنين ما يختلفوش. ممكن يفرق يوم عن رؤية الهلال في مصر.\n'
      'المناسبات هنا تعريف بالتواريخ، مش فتاوى.',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: RedaColors.muted.withValues(alpha: 0.85),
        fontSize: 11,
        height: 1.9,
      ),
    );
  }
}
