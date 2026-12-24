/// المنبّه لازم يضرب على ساعة المدينة المختارة، مش على ساعة الموبايل.
///
/// الشاشة بتعرض مواقيت المدينة زي ما هي بساعة المدينة. الاختبارات دي بتقارن
/// اللحظة الحقيقية (UTC) اللي المنبّه هيتسجّل عليها، عشان توقيت الموبايل اللي
/// الاختبار شغال عليه ما يخبّيش الغلط.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/adhan/adhan_calculator.dart';
import 'package:reda/features/adhan/adhan_models.dart';
import 'package:reda/features/adhan/adhan_schedule.dart';
import 'package:reda/features/prayer/city_clock.dart';
import 'package:reda/features/prayer/prayer_location.dart';
import 'package:timezone/timezone.dart' as tz;

const PrayerLocation berlin = PrayerLocation(
  cityId: '2950159',
  cityName: 'برلين',
  countryCode: 'DE',
  countryName: 'ألمانيا',
  latitude: 52.52437,
  longitude: 13.41053,
  timeZone: 'Europe/Berlin',
);

const PrayerLocation cairoWithZone = PrayerLocation.cairo;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ساعة المدينة', () {
    test('نفس اللحظة بتتعرض على ساعة المدينة، مش ساعة الموبايل', () {
      final DateTime instant = DateTime.utc(2026, 12, 22, 15, 0);
      final DateTime inCairo = inCityClock(instant, 'Africa/Cairo');
      final DateTime inBerlin = inCityClock(instant, 'Europe/Berlin');
      expect(inCairo.hour, 17);
      expect(inBerlin.hour, 16);
      expect(inCairo.toUtc(), instant);
      expect(inBerlin.toUtc(), instant);
    });

    test('ساعة حيطة المدينة بترجع اللحظة الحقيقية اللي بتقابلها', () {
      final DateTime moment = cityWallClock(
        'Europe/Berlin',
        year: 2026,
        month: 12,
        day: 22,
        hour: 17,
        minute: 0,
      );
      // برلين في ديسمبر UTC+1.
      expect(moment.toUtc(), DateTime.utc(2026, 12, 22, 16, 0));
    });

    test('المدينة اللي من غير توقيت بترجع لسلوك الموبايل، مش لوقت مخترع', () {
      final DateTime moment = cityWallClock(
        null,
        year: 2026,
        month: 12,
        day: 22,
        hour: 17,
        minute: 0,
      );
      expect(moment, DateTime(2026, 12, 22, 17, 0));
    });

    test('اسم توقيت مش معروف ما بيكسرش التطبيق، بس بيتسجّل', () {
      final DateTime moment = cityWallClock(
        'Not/AZone',
        year: 2026,
        month: 12,
        day: 22,
        hour: 5,
        minute: 14,
      );
      expect(moment, DateTime(2026, 12, 22, 5, 14));
      // الفشل ما يعديش في هدوء: الاسم بيتسجّل عشان يبان في الاختبارات والتشخيص.
      expect(unresolvedCityZones, contains('Not/AZone'));
    });
  });

  group('يوم الحساب هو يوم المدينة المختارة', () {
    // ٢٢ ديسمبر ٢٣:٣٠ UTC = ٢٣ ديسمبر ٠٠:٣٠ في القاهرة، و٢٣:٣٠ في لندن.
    final DateTime now = DateTime.utc(2026, 12, 22, 23, 30);

    test('اليوم بيتقرأ من ساعة المدينة، مش من ساعة الموبايل', () {
      expect(cityToday('Africa/Cairo', now), DateTime(2026, 12, 23));
      expect(cityToday('Europe/London', now), DateTime(2026, 12, 22));
      expect(cityToday('Asia/Riyadh', now), DateTime(2026, 12, 23));
    });

    test('قايمة الأذانات بتبدأ من يوم المدينة', () {
      final List<AdhanSlot> slots = buildAdhanSlots(
        now: now,
        days: 1,
        firstDay: cityToday('Africa/Cairo', now),
        dayTimes: (DateTime day) => <String, DateTime>{
          'Fajr': cityWallClock(
            'Africa/Cairo',
            year: day.year,
            month: day.month,
            day: day.day,
            hour: 5,
            minute: 14,
          ),
        },
      );
      expect(slots, isNotEmpty);
      // فجر ٢٣ ديسمبر في القاهرة = ٠٣:١٤ UTC يوم ٢٣، مش فجر ٢٢.
      expect(slots.first.at.toUtc(), DateTime.utc(2026, 12, 23, 3, 14));
    });

    test('مصدر المواقيت بيمشي على يوم المدينة حتى لو الموبايل لسه في اليوم اللي قبله', () {
      final AdhanScheduleSource source = AdhanScheduleSource(
        location: cairoWithZone,
        cachedTimings: const <String, String>{
          'Fajr': '05:14',
          'Dhuhr': '11:54',
          'Asr': '14:41',
          'Maghrib': '17:00',
          'Isha': '18:23',
        },
        cachedDay: now,
      );
      final List<AdhanSlot> slots = source.slotsFrom(now, days: 1);
      expect(slots, isNotEmpty);
      final tz.TZDateTime first = slots.first.at as tz.TZDateTime;
      expect(first.day, 23);
      expect(first.location.name, 'Africa/Cairo');
    });

    test('من غير مدينة مختارة بيفضل على يوم الموبايل', () {
      final DateTime deviceToday = cityToday(null, now);
      final DateTime local = now.toLocal();
      expect(deviceToday, DateTime(local.year, local.month, local.day));
    });
  });

  group('الحساب على الموبايل بيستخدم توقيت المدينة', () {
    test('مواقيت برلين بتتسجّل على ساعة برلين مهما كان توقيت الموبايل', () {
      final Map<String, DateTime>? times = calculatePrayerTimes(
        location: berlin,
        day: DateTime(2026, 12, 22),
      );
      expect(times, isNotNull);
      for (final MapEntry<String, DateTime> entry in times!.entries) {
        expect(
          entry.value,
          isA<tz.TZDateTime>(),
          reason: '${entry.key} المفروض يكون على ساعة المدينة',
        );
        final tz.TZDateTime value = entry.value as tz.TZDateTime;
        expect(value.location.name, 'Europe/Berlin');
        // فرق UTC عن ساعة برلين في ديسمبر ساعة واحدة.
        expect(value.toUtc().hour, (value.hour - 1) % 24);
      }
    });

    test('القاهرة وبرلين في نفس اللحظة مش نفس الساعة', () {
      final Map<String, DateTime>? cairo = calculatePrayerTimes(
        location: cairoWithZone,
        day: DateTime(2026, 12, 22),
      );
      final Map<String, DateTime>? inBerlin = calculatePrayerTimes(
        location: berlin,
        day: DateTime(2026, 12, 22),
      );
      expect(cairo, isNotNull);
      expect(inBerlin, isNotNull);
      // القاهرة UTC+2 وبرلين UTC+1 في ديسمبر: الظهر في القاهرة مش هو الظهر
      // في برلين، وده الفرق اللي كان بيخلّي المنبّه يضرب غلط.
      expect(cairo!['Dhuhr']!.hour, 11);
      expect(inBerlin!['Dhuhr']!.hour, 12);
      expect(cairo['Dhuhr']!.toUtc(), isNot(inBerlin['Dhuhr']!.toUtc()));
    });
  });

  group('الاحتياطي من الخادم بيستخدم توقيت المدينة', () {
    const Map<String, String> timings = <String, String>{
      'Fajr': '05:14',
      'Dhuhr': '11:54',
      'Asr': '14:41',
      'Maghrib': '17:00',
      'Isha': '18:23',
    };

    test('برلين: «١٧:٠٠» يعني ١٦:٠٠ UTC', () {
      final Map<String, DateTime>? times = hhmmToDateTimes(
        timings,
        DateTime(2026, 12, 22),
        timeZone: 'Europe/Berlin',
      );
      expect(times, isNotNull);
      expect(times!['Maghrib']!.toUtc(), DateTime.utc(2026, 12, 22, 16, 0));
    });

    test('مصر في برلين: الأذان بيمشي على ساعة القاهرة المختارة', () {
      final AdhanScheduleSource source = AdhanScheduleSource(
        location: cairoWithZone,
        cachedTimings: timings,
        cachedDay: DateTime(2026, 12, 21),
      );
      final Map<String, DateTime>? times = source.timesFor(DateTime(2026, 12, 21));
      expect(times, isNotNull);
      // القاهرة UTC+2: الفجر ٠٥:١٤ = ٠٣:١٤ UTC، مهما كان الموبايل فين.
      expect(times!['Fajr']!.toUtc(), DateTime.utc(2026, 12, 21, 3, 14));
    });

    test('المواعيد الجاية كلها على ساعة المدينة', () {
      final AdhanScheduleSource source = AdhanScheduleSource(
        location: berlin,
        cachedTimings: timings,
        cachedDay: DateTime(2026, 12, 21),
      );
      final List<AdhanSlot> slots = buildAdhanSlots(
        now: DateTime.utc(2026, 12, 21, 0, 0),
        dayTimes: source.timesFor,
        days: 1,
      );
      expect(slots, isNotEmpty);
      for (final AdhanSlot slot in slots) {
        expect((slot.at as tz.TZDateTime).location.name, 'Europe/Berlin');
      }
    });
  });

  group('بيانات المدن فيها توقيت لكل مدينة', () {
    test('كل مدينة في الأصل المحزّم معاها توقيت، والقاهرة وبرلين صح', () {
      final List<dynamic> rows =
          jsonDecode(
                File('assets/cities/geonames-cities.json').readAsStringSync(),
              )
              as List<dynamic>;
      expect(rows.length, greaterThan(30000));
      final List<String> without = <String>[];
      String? cairoZone;
      String? berlinZone;
      for (final dynamic row in rows) {
        final Map<String, dynamic> city = row as Map<String, dynamic>;
        final Object? zone = city['tz'];
        if (zone is! String || zone.isEmpty) {
          without.add(city['id'].toString());
          continue;
        }
        if (city['id'].toString() == '360630') cairoZone = zone;
        if (city['id'].toString() == '2950159') berlinZone = zone;
      }
      expect(without, isEmpty);
      expect(cairoZone, 'Africa/Cairo');
      expect(berlinZone, 'Europe/Berlin');
    });
  });
}
