import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/ramadan/ramadan_logic.dart';

import 'test_helpers.dart';

void main() {
  group('حالة رمضان', () {
    test('قبل رمضان: بيعدّ الأيام ويقول التاريخ الصح', () {
      // ٢٢ ديسمبر ٢٠٢٦ = ١٣ رجب ١٤٤٨. أول رمضان ١٤٤٨ = ٨ فبراير ٢٠٢٧ (من الـAPI).
      final RamadanStatus status = ramadanStatus(DateTime(2026, 12, 22))!;
      expect(status.phase, RamadanPhase.before);
      expect(status.ramadanStart, DateTime(2027, 2, 8));
      expect(status.daysUntilRamadan, 48);
      expect(status.dayOfRamadan, isNull);
      expect(status.isLastTenNights, isFalse);
      expect(status.isFar, isFalse);
    });

    test('جوه رمضان: رقم اليوم والأيام الباقية', () {
      // أول رمضان ١٤٤٧ = ١٨ فبراير ٢٠٢٦، والشهر ٣٠ يوم.
      final RamadanStatus status = ramadanStatus(DateTime(2026, 2, 20))!;
      expect(status.phase, RamadanPhase.during);
      expect(status.ramadanStart, DateTime(2026, 2, 18));
      expect(status.ramadanLength, 30);
      expect(status.dayOfRamadan, 3);
      expect(status.daysLeftInRamadan, 27);
      expect(status.ramadanEnd, DateTime(2026, 3, 19));
    });

    test('أول يوم في رمضان وآخر يوم', () {
      final RamadanStatus first = ramadanStatus(DateTime(2027, 2, 8))!;
      expect(first.phase, RamadanPhase.during);
      expect(first.dayOfRamadan, 1);

      // رمضان ١٤٤٨ ٢٩ يوم، فآخر يوم ٨ مارس ٢٠٢٧.
      final RamadanStatus last = ramadanStatus(DateTime(2027, 3, 8))!;
      expect(last.phase, RamadanPhase.during);
      expect(last.dayOfRamadan, 29);
      expect(last.daysLeftInRamadan, 0);
      expect(last.ramadanEnd, DateTime(2027, 3, 8));
    });

    test('العشر الأواخر والليالي الوترية', () {
      final RamadanStatus night23 = ramadanStatus(DateTime(2026, 3, 12))!;
      expect(night23.dayOfRamadan, 23);
      expect(night23.isLastTenNights, isTrue);
      expect(night23.isOddNight, isTrue);

      final RamadanStatus night22 = ramadanStatus(DateTime(2026, 3, 11))!;
      expect(night22.dayOfRamadan, 22);
      expect(night22.isLastTenNights, isTrue);
      expect(night22.isOddNight, isFalse);

      final RamadanStatus day20 = ramadanStatus(DateTime(2026, 3, 9))!;
      expect(day20.dayOfRamadan, 20);
      expect(day20.isLastTenNights, isFalse);
    });

    test('بعد رمضان: بيعدّ لللي جاي', () {
      // ١ أبريل ٢٠٢٦ = بعد رمضان ١٤٤٧. رمضان ١٤٤٨ بيبدأ ٨ فبراير ٢٠٢٧.
      final RamadanStatus status = ramadanStatus(DateTime(2026, 4, 1))!;
      expect(status.phase, RamadanPhase.after);
      expect(status.nextRamadanStart, DateTime(2027, 2, 8));
      expect(status.daysUntilNextRamadan, 313);
      expect(status.ramadanEnd, DateTime(2026, 3, 19));
      expect(status.dayOfRamadan, isNull);
    });

    test('لما رمضان يبقى بعيد، بنقول كده بدل ما نعرض عدّاد قريب', () {
      final RamadanStatus status = ramadanStatus(DateTime(2027, 6, 1))!;
      expect(status.phase, RamadanPhase.after);
      expect(status.daysUntilNextRamadan, greaterThan(60));
      expect(status.isFar, isTrue);
    });

    test('التاريخ برّه مدى التقويم بيرجّع null بدل تاريخ مخترع', () {
      expect(ramadanStatus(DateTime(1800, 1, 1)), isNull);
      expect(ramadanStatus(DateTime(2200, 1, 1)), isNull);
    });

    test('أول السنة الهجرية: رمضان اللي جاي هو رمضان نفس السنة', () {
      // ١٦ يونيو ٢٠٢٦ = ١ محرم ١٤٤٨، فالجاي رمضان ١٤٤٨ (٨ فبراير ٢٠٢٧).
      final RamadanStatus status = ramadanStatus(DateTime(2026, 6, 16))!;
      expect(status.phase, RamadanPhase.before);
      expect(status.ramadanStart, DateTime(2027, 2, 8));
      expect(
        status.daysUntilRamadan,
        DateTime(2027, 2, 8).difference(DateTime(2026, 6, 16)).inDays,
      );
    });

    test('آخر السنة الهجرية: رمضان اللي جاي في السنة اللي بعدها', () {
      // ١ مايو ٢٠٢٦ في ذو القعدة ١٤٤٧، أي بعد رمضان ١٤٤٧ وقبل رمضان ١٤٤٨.
      final RamadanStatus status = ramadanStatus(DateTime(2026, 5, 1))!;
      expect(status.hijri.year, 1447);
      expect(status.hijri.month, 11);
      expect(status.phase, RamadanPhase.after);
      expect(status.nextRamadanStart, DateTime(2027, 2, 8));
      expect(status.ramadanStart, DateTime(2026, 2, 18));
    });
  });

  group('أوقات السحور والإفطار', () {
    test('بتاخد الفجر والمغرب من نفس مواقيت الصلاة', () {
      final ({String suhoorEnds, String iftar})? times = fastingTimes(kTestTimings);
      expect(times, isNotNull);
      expect(times!.suhoorEnds, '٥:١٤ ص');
      expect(times.iftar, '٥:٠٠ م');
    });

    test('لو المواقيت ناقصة بترجّع null بدل وقت مخترع', () {
      expect(fastingTimes(<String, String>{}), isNull);
      expect(fastingTimes(<String, String>{'Fajr': '05:14'}), isNull);
      expect(fastingTimes(<String, String>{'Maghrib': '17:00'}), isNull);
    });
  });

  group('نص العدّاد', () {
    test('عربي صح للأرقام الصغيرة', () {
      expect(daysLeftText(0), 'النهاردة');
      expect(daysLeftText(1), 'باقي يوم واحد');
      expect(daysLeftText(2), 'باقي يومين');
      expect(daysLeftText(5), 'باقي ٥ أيام');
      expect(daysLeftText(48), 'باقي ٤٨ يوم');
      expect(daysLeftText(313), 'باقي ٣١٣ يوم');
    });
  });
}
