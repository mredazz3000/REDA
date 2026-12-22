import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/hijri/hijri_date.dart';
import 'package:reda/features/hijri/islamic_occasions.dart';
import 'package:reda/features/hijri/ummalqura_table.dart';
import 'package:reda/main.dart' show hijriToArabic;

import 'hijri_fixture.dart';

void main() {
  group('التحويل الهجري — مطابقة لمصدر المواقيت', () {
    test('كل تواريخ الـAPI بتتحوّل بنفس الناتج', () {
      // ١٤٦ يوم حقيقي من خمس شهور هجرية، مسحوبين من Aladhan API.
      expect(kAladhanHijriFixtures.length, greaterThan(100));
      for (final List<int> row in kAladhanHijriFixtures) {
        final DateTime gregorian = DateTime(row[0], row[1], row[2]);
        final HijriDate? hijri = hijriFromDate(gregorian);
        expect(
          hijri,
          isNotNull,
          reason: 'مفيش تحويل لـ$gregorian',
        );
        expect(
          <int>[hijri!.year, hijri.month, hijri.day],
          <int>[row[3], row[4], row[5]],
          reason: 'اليوم $gregorian اتوقّع ${row[3]}-${row[4]}-${row[5]}',
        );
      }
    });

    test('التحويل العكسي بيرجّع نفس اليوم الميلادي', () {
      for (final List<int> row in kAladhanHijriFixtures) {
        final HijriDate hijri = HijriDate(year: row[3], month: row[4], day: row[5]);
        expect(dateFromHijri(hijri), DateTime(row[0], row[1], row[2]));
      }
    });

    test('التاريخ اللي في الرئيسية والتقويم بيمرّوا على نفس دالة التنسيق', () {
      // الرئيسية بتعرض `hijriToArabic` على النص اللي جاي من الـAPI،
      // والتقويم بيعرض نفس الدالة على تاريخ محسوب محليًا. نفس النص = نفس العرض.
      final HijriDate? hijri = hijriFromDate(DateTime(2026, 12, 22));
      expect(hijri, const HijriDate(year: 1448, month: 7, day: 13));
      expect(hijri!.raw, '13-07-1448');
      expect(hijri.arabic, hijriToArabic('13-07-1448'));
      expect(hijri.arabic, '١٣ رجب ١٤٤٨ هـ');
    });
  });

  group('أطوال الشهور والمدى', () {
    test('كل شهر هجري في الجدول ٢٩ أو ٣٠ يوم', () {
      // استثناء واحد في الجدول المصدر نفسه: صفر ١٣٦٤ هـ مسجّل ٢٨ يوم. ده في
      // ١٩٤٥ م، برّه أي مدى التطبيق بيستخدمه، وكل التواريخ الحديثة مطابقة
      // للـAPI يوم بيوم (اختبار التواريخ فوق). بنسجّله زي ما هو بدل ما نعدّله.
      for (int year = kUmmAlQuraFirstYear; year <= kUmmAlQuraLastYear; year++) {
        int total = 0;
        for (int month = 1; month <= 12; month++) {
          final int length = hijriMonthLength(year, month);
          if (year == 1364 && month == 8) {
            expect(length, 28);
            total += length;
            continue;
          }
          expect(length, anyOf(29, 30), reason: 'شهر $year-$month طوله $length');
          total += length;
        }
        expect(total, anyOf(353, 354, 355), reason: 'سنة $year طولها $total');
      }
    });

    test('شهر بيوم زيادة أو ناقص بيتحسب صح', () {
      // محرم ١٤٤٨ من الـAPI: ٢٩ يوم (١٦ يونيو → ١٤ يوليو ٢٠٢٦).
      expect(hijriMonthLength(1448, 1), 29);
      expect(hijriMonthLength(1447, 12), 29);
      expect(dateFromHijri(const HijriDate(year: 1448, month: 1, day: 29)),
          DateTime(2026, 7, 14));
      expect(dateFromHijri(const HijriDate(year: 1448, month: 1, day: 30)), isNull);
      expect(dateFromHijri(const HijriDate(year: 1448, month: 2, day: 1)),
          DateTime(2026, 7, 15));
    });

    test('التواريخ برّه الجدول بترجّع null بدل تاريخ مخترع', () {
      expect(hijriFromDate(DateTime(1800, 1, 1)), isNull);
      expect(hijriFromDate(DateTime(2100, 1, 1)), isNull);
      expect(dateFromHijri(const HijriDate(year: 1300, month: 1, day: 1)), isNull);
      expect(dateFromHijri(const HijriDate(year: 1448, month: 13, day: 1)), isNull);
      expect(dateFromHijri(const HijriDate(year: 1448, month: 0, day: 1)), isNull);
      expect(() => hijriMonthLength(1300, 1), throwsRangeError);
    });

    test('الحدود: أول وآخر يوم في الجدول', () {
      // محرم ١٣٥٦ هـ = ١٤ مارس ١٩٣٧ م.
      final DateTime first = DateTime(1937, 3, 14);
      expect(hijriFromDate(first), const HijriDate(year: 1356, month: 1, day: 1));
      expect(hijriFromDate(DateTime(1937, 3, 13)), isNull);
    });
  });

  group('تنقّل الشهور', () {
    test('شهر لقدام وشهر لورا', () {
      expect(shiftHijriMonth(1448, 7, 1), (year: 1448, month: 8));
      expect(shiftHijriMonth(1448, 12, 1), (year: 1449, month: 1));
      expect(shiftHijriMonth(1448, 1, -1), (year: 1447, month: 12));
    });

    test('التنقّل بيقف عند حدود الجدول', () {
      expect(shiftHijriMonth(kUmmAlQuraFirstYear, 1, -1), isNull);
      expect(shiftHijriMonth(kUmmAlQuraLastYear, 12, 1), isNull);
      expect(shiftHijriMonth(kUmmAlQuraFirstYear, 1, 0),
          (year: kUmmAlQuraFirstYear, month: 1));
    });

    test('أيام الشهر الميلادية متتالية وطولها نفس طول الشهر الهجري', () {
      final List<DateTime> days = hijriMonthDays(1448, 9);
      expect(days.length, hijriMonthLength(1448, 9));
      for (int i = 1; i < days.length; i++) {
        expect(days[i].difference(days[i - 1]).inDays, 1);
      }
      expect(hijriFromDate(days.first), const HijriDate(year: 1448, month: 9, day: 1));
      expect(hijriFromDate(days.last),
          HijriDate(year: 1448, month: 9, day: days.length));
    });
  });

  group('ترتيب الأيام', () {
    test('الأسبوع بيبدأ بالسبت زي مصر', () {
      // ١٩ ديسمبر ٢٠٢٦ سبت.
      expect(egyptWeekdayIndex(DateTime(2026, 12, 19)), 0);
      expect(egyptWeekdayIndex(DateTime(2026, 12, 20)), 1);
      expect(egyptWeekdayIndex(DateTime(2026, 12, 22)), 3);
      expect(egyptWeekdayIndex(DateTime(2026, 12, 25)), 6);
      expect(kEgyptWeekdayShort.length, 7);
      expect(kEgyptWeekdayFull[3], 'الثلاثاء');
      // الاختصارات تلات حروف ومختلفة عن بعض، عشان تبان في رأس التقويم.
      expect(kEgyptWeekdayShort.toSet().length, 7);
      for (final String short in kEgyptWeekdayShort) {
        expect(short.length, 3);
      }
      expect(kEgyptWeekdayShort.first, 'سبت');
      expect(kEgyptWeekdayShort.last, 'جمع');
    });

    test('اسم اليوم مع التاريخ الهجري', () {
      final DateTime date = DateTime(2026, 12, 22);
      expect(
        formatHijriWithWeekday(hijriFromDate(date)!, date),
        'الثلاثاء ١٣ رجب ١٤٤٨ هـ',
      );
    });
  });

  group('أقرب مناسبة بعد يوم', () {
    test('من ١٣ رجب ١٤٤٨، الجاي هو الإسراء والمعراج بعد ١٤ يوم', () {
      final NextOccasion? next =
          nextOccasionAfter(const HijriDate(year: 1448, month: 7, day: 13));
      expect(next, isNotNull);
      expect(next!.occasion.title, 'الإسراء والمعراج');
      expect(next.daysAway, 14);
      expect(next.date, DateTime(2027, 1, 5));
      expect(next.hijri, const HijriDate(year: 1448, month: 7, day: 27));
    });

    test('اليوم اللي فيه مناسبة بيدوّر على اللي بعده، مش عليه', () {
      // ٢٧ رجب نفسه: الجاي هو أول رمضان.
      final NextOccasion? next =
          nextOccasionAfter(const HijriDate(year: 1448, month: 7, day: 27));
      expect(next!.occasion.title, 'أول رمضان');
      expect(next.hijri, const HijriDate(year: 1448, month: 9, day: 1));
      expect(next.date, DateTime(2027, 2, 8));
    });

    test('بيعدّي السنة الهجرية صح', () {
      // من ١ ذو الحجة ١٤٤٨ (آخر الشهر التاسع) الجاي هو يوم عرفة.
      final NextOccasion? next =
          nextOccasionAfter(const HijriDate(year: 1448, month: 12, day: 1));
      expect(next!.occasion.title, 'عشر ذي الحجة');
      expect(next.daysAway, 1);
    });

    test('لو مفيش مناسبة أو التاريخ برّه المدى، بيرجّع null', () {
      expect(nextOccasionAfter(const HijriDate(year: 1300, month: 1, day: 1)), isNull);
      expect(
        nextOccasionAfter(const HijriDate(year: 1500, month: 12, day: 29), maxDays: 1),
        isNull,
      );
    });

    test('نص عدد الأيام', () {
      expect(daysAwayText(1), 'بعد يوم واحد');
      expect(daysAwayText(2), 'بعد يومين');
      expect(daysAwayText(5), 'بعد ٥ أيام');
      expect(daysAwayText(14), 'بعد ١٤ يوم');
    });
  });
}
