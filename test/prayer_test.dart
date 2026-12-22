import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/prayer/prayer_location.dart';
import 'package:reda/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

void main() {
  group('الصلاة الجاية', () {
    test('الشروق مش صلاة، فمينفعش يبقى الصلاة الجاية', () {
      // الساعة ٦:٠٠ الصبح: الشروق ٦:٢٠ لسه جاي، بس هو مش صلاة.
      final NextPrayer? next = nextPrayer(kTestTimings, nowMinutes: 6 * 60);
      expect(next, isNotNull);
      expect(next!.key, 'Dhuhr');
      expect(next.name, 'الظهر');
      expect(next.time, '11:54');
    });

    test('بعد الفجر بشوية، الجاية الظهر مش الشروق', () {
      final NextPrayer? next = nextPrayer(kTestTimings, nowMinutes: 5 * 60 + 30);
      expect(next!.key, isNot('Sunrise'));
      expect(next.key, 'Dhuhr');
    });

    test('قبل الفجر، الجاية هي الفجر', () {
      final NextPrayer? next = nextPrayer(kTestTimings, nowMinutes: 4 * 60);
      expect(next!.key, 'Fajr');
      expect(next.minutesLeft, 74);
    });

    test('بعد العشاء، بيلف على فجر بكرة', () {
      final NextPrayer? next = nextPrayer(kTestTimings, nowMinutes: 23 * 60);
      expect(next!.key, 'Fajr');
      // من ١١ بالليل لفجر ٥:١٤ الصبح.
      expect(next.minutesLeft, 374);
    });

    test('بالظبط في وقت الصلاة، بينتقل للي بعدها', () {
      final NextPrayer? next = nextPrayer(kTestTimings, nowMinutes: toMinutes('11:54').toDouble());
      expect(next!.key, 'Asr');
    });

    test('لو المواقيت ناقصة، بيرجّع null بدل ما يخترع وقت', () {
      final NextPrayer? next = nextPrayer(<String, String>{}, nowMinutes: 600);
      expect(next, isNull);
    });

    test('كل الصلوات الخمس بتظهر بالترتيب من غير الشروق', () {
      final Set<String> seen = <String>{};
      for (int minute = 0; minute < 24 * 60; minute += 5) {
        final NextPrayer? next = nextPrayer(kTestTimings, nowMinutes: minute.toDouble());
        if (next != null) seen.add(next.key);
      }
      expect(seen, <String>{'Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'});
      expect(seen.contains('Sunrise'), isFalse);
    });
  });

  group('تنسيق الأوقات', () {
    test('١٢ ساعة', () {
      expect(to12Hour('05:13'), '٥:١٣ ص');
      expect(to12Hour('16:59'), '٤:٥٩ م');
      expect(to12Hour('12:00'), '١٢:٠٠ م');
      expect(to12Hour('00:05'), '١٢:٠٥ ص');
    });

    test('الدقايق', () {
      expect(toMinutes('05:13'), 313);
      expect(toMinutes('16:59'), 1019);
    });

    test('التاريخ الهجري', () {
      expect(hijriToArabic('11-07-1448'), '١١ رجب ١٤٤٨ هـ');
      expect(hijriToArabic('01-09-1447'), '١ رمضان ١٤٤٧ هـ');
      expect(hijriToArabic('نص غير متوقع'), 'نص غير متوقع');
    });

    test('التاريخ الميلادي بالعربي', () {
      expect(formatGregorianShort(DateTime(2026, 12, 22)), '٢٢ ديسمبر ٢٠٢٦');
      expect(formatGregorianArabic(DateTime(2026, 12, 22)), 'الثلاثاء ٢٢ ديسمبر ٢٠٢٦');
    });

    test('نص العد التنازلي', () {
      expect(countdownText(0), 'باقي ٠ دقيقة');
      expect(countdownText(45), 'باقي ٤٥ دقيقة');
      expect(countdownText(60), 'باقي ١ ساعة');
      expect(countdownText(309), 'باقي ٥ ساعة و٩ دقيقة');
    });
  });

  group('خدمة المواقيت', () {
    test('بتحوّل رد الخادم لمواقيت', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final PrayerTimes times = await okService().fetch(PrayerLocation.cairo);
      expect(times.timings['Fajr'], '05:14');
      expect(times.timings['Sunrise'], '06:47');
      expect(times.hijri, '١٣ رجب ١٤٤٨ هـ');
      expect(times.city, PrayerLocation.cairo.displayName);
    });

    test('بترمي خطأ واضح لو الخادم رد بخطأ', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await expectLater(
        failingService().fetch(PrayerLocation.cairo),
        throwsA(isA<PrayerException>()),
      );
    });

    test('رسالة الخطأ عربية ومفهومة', () {
      expect(friendlyPrayerError(const PrayerException('الخادم رد بخطأ 500.')),
          'الخادم رد بخطأ 500.');
      expect(friendlyPrayerError(const FormatException('bad')), contains('غير متوقع'));
    });
  });
}
