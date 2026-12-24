/// قاعدة التوقيتات المدمجة لازم تعرف كل توقيت في كتالوج المدن.
///
/// الاختبار ده بيمشي على الكتالوج كله (٣٥٦ اسم توقيت). أي اسم مش موجود في
/// القاعدة بيرجع لساعة الموبايل في هدوء، فبدل ما الغلط يفضل مستخبي، هنا بيفشل
/// الاختبار ويقول الأسماء الناقصة.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/prayer/city_clock.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<dynamic> cities =
      jsonDecode(File('assets/cities/geonames-cities.json').readAsStringSync())
          as List<dynamic>;
  final Set<String> zones = <String>{
    for (final dynamic city in cities)
      if ((city as Map<String, dynamic>)['tz'] is String &&
          (city['tz'] as String).isNotEmpty)
        city['tz'] as String,
  };

  test('الكتالوج فيه توقيتات فعلًا', () {
    expect(zones.length, greaterThan(300));
  });

  test('كل توقيت في كتالوج المدن بيتحول، ومفيش ولا واحد بيرجع لساعة الموبايل', () {
    final List<String> failed = <String>[];
    for (final String zone in zones) {
      if (cityClock(zone) == null) failed.add(zone);
    }
    expect(
      failed,
      isEmpty,
      reason: 'توقيتات مش موجودة في قاعدة البيانات المدمجة: $failed',
    );
    expect(unresolvedCityZones, isEmpty);
  });

  test('توقيت كان ناقص في المجموعة المختصرة بقى شغال، والتاريخ على ساعته', () {
    // Europe/Saratov من الـ١٥ اللي مش موجودين في data/latest.dart بتاع timezone
    // 0.10.1 (UTC+4 طول السنة). قبل التغيير كان بيرجع لساعة الموبايل.
    final tz.Location? saratov = cityClock('Europe/Saratov');
    expect(saratov, isNotNull);
    final DateTime instant = DateTime.utc(2026, 12, 22, 12, 0);
    final DateTime there = inCityClock(instant, 'Europe/Saratov');
    expect(there.hour, 16);
    expect(there.toUtc(), instant);
    expect(unresolvedCityZones, isEmpty);
  });
}
