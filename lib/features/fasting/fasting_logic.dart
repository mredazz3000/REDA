import '../../quran/quran_models.dart' show arabicNumber;
import '../hijri/hijri_date.dart';
import 'fasting_models.dart';

/// حسابات سجل الصيام: شبكة الشهر، والملخصات، والتواريخ.
///
/// كل الدوال هنا نقية (بتاخد بيانات وبترجّع نتيجة) عشان تتختبر لوحدها،
/// والشاشة بس هي اللي بترسم النتيجة.

/// أيام الأسبوع بالترتيب المصري: الأسبوع يبدأ بالسبت.
const List<String> kFastingWeekdays = <String>[
  'السبت',
  'الأحد',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
];

/// الحروف اللي بتظهر فوق شبكة الشهر.
const List<String> kFastingWeekdayLetters = <String>['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];

/// عمود اليوم في شبكة الأسبوع (٠ = السبت، ٦ = الجمعة).
int fastingWeekdayColumn(DateTime date) => (date.weekday + 1) % 7;

/// عدد أيام الشهر.
int daysInMonth(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

/// أول يوم في الشهر.
DateTime monthStart(DateTime date) => DateTime(date.year, date.month, 1);

/// بيزوّد أو ينقّص شهور مع الحفاظ على أول الشهر.
DateTime addMonths(DateTime month, int delta) =>
    DateTime(month.year, month.month + delta, 1);

/// شبكة الشهر: خانات فاضية (`null`) قبل أول يوم، وبعدها أيام الشهر بالترتيب.
List<DateTime?> fastingMonthGrid(DateTime month) {
  final DateTime first = monthStart(month);
  final int total = daysInMonth(first);
  final List<DateTime?> cells = <DateTime?>[
    ...List<DateTime?>.filled(fastingWeekdayColumn(first), null),
  ];
  for (int day = 1; day <= total; day++) {
    cells.add(DateTime(first.year, first.month, day));
  }
  return cells;
}

/// هل اليوم ده في المستقبل؟ الأيام المستقبلية مش بتتسجل.
bool isFutureDay(DateTime day, DateTime today) =>
    fastingDateOnly(day).isAfter(fastingDateOnly(today));

/// هل نقدر نسجّل اليوم ده؟
bool isRecordableDay(DateTime day, DateTime today) => !isFutureDay(day, today);

/// ملخص شهر واحد.
class FastingMonthSummary {
  const FastingMonthSummary({
    required this.fasted,
    required this.notFasted,
    required this.exempt,
    required this.recorded,
  });

  final int fasted;
  final int notFasted;
  final int exempt;
  final int recorded;

  bool get isEmpty => recorded == 0;
}

/// ملخص السجل كله.
class FastingTotals {
  const FastingTotals({
    required this.fasted,
    required this.notFasted,
    required this.exempt,
    required this.recorded,
  });

  final int fasted;
  final int notFasted;
  final int exempt;
  final int recorded;
}

/// بيلخّص الشهر اللي فيه [month].
FastingMonthSummary summarizeMonth(
  Iterable<FastingEntry> entries,
  DateTime month,
) {
  int fasted = 0;
  int notFasted = 0;
  int exempt = 0;
  for (final FastingEntry entry in entries) {
    if (entry.date.year != month.year || entry.date.month != month.month) continue;
    switch (entry.state) {
      case FastingState.fasted:
        fasted++;
      case FastingState.missed:
        notFasted++;
      case FastingState.exempt:
        exempt++;
      case FastingState.cleared:
        break;
    }
  }
  return FastingMonthSummary(
    fasted: fasted,
    notFasted: notFasted,
    exempt: exempt,
    recorded: fasted + notFasted + exempt,
  );
}

/// بيلخّص السجل كله، وهو مصدر العداد اللي بيكبر مع الاستخدام.
FastingTotals summarizeTotals(Iterable<FastingEntry> entries) {
  int fasted = 0;
  int notFasted = 0;
  int exempt = 0;
  for (final FastingEntry entry in entries) {
    switch (entry.state) {
      case FastingState.fasted:
        fasted++;
      case FastingState.missed:
        notFasted++;
      case FastingState.exempt:
        exempt++;
      case FastingState.cleared:
        break;
    }
  }
  return FastingTotals(
    fasted: fasted,
    notFasted: notFasted,
    exempt: exempt,
    recorded: fasted + notFasted + exempt,
  );
}

/// «ديسمبر ٢٠٢٦» من غير أي مكتبة تواريخ.
String fastingMonthTitle(DateTime month) {
  const List<String> names = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return '${names[month.month - 1]} ${arabicNumber(month.year)}';
}

/// الشهر الهجري اللي بيغطي الشهر الميلادي، لو التقويم بيدعم التاريخ ده.
///
/// لو الشهر الميلادي واقع في شهرين هجريين بنقول الاتنين، ولو التاريخ برّه
/// مدى التقويم بنرجّع `null` بدل ما نخترع تاريخ.
String? fastingHijriLabel(DateTime month) {
  final DateTime first = monthStart(month);
  final DateTime last = DateTime(first.year, first.month, daysInMonth(first));
  final HijriDate? start = hijriFromDate(first);
  final HijriDate? end = hijriFromDate(last);
  if (start == null || end == null) return null;
  if (start.month == end.month && start.year == end.year) {
    return '${start.monthName} ${arabicNumber(start.year)} هـ';
  }
  return '${start.monthName} – ${end.monthName} ${arabicNumber(end.year)} هـ';
}

/// وصف اليوم للقارئ: «الثلاثاء ٢٢ ديسمبر ٢٠٢٦».
String fastingDayLabel(DateTime day) {
  final String weekday = kFastingWeekdays[fastingWeekdayColumn(day)];
  return '$weekday ${arabicNumber(day.day)} ${fastingMonthTitle(day).split(' ').first} '
      '${arabicNumber(day.year)}';
}
