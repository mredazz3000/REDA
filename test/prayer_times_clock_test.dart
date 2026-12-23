import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/features/prayer/prayer_controller.dart';
import 'package:reda/features/prayer/prayer_times_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

/// المواقيت المعروضة مواقيت المدينة المختارة، فالصلاة الجاية والعد التنازلي
/// والتاريخ لازم يتقاسوا على ساعة المدينة، مش على ساعة الموبايل.
void main() {
  /// لحظة واحدة ثابتة: موبايل على توقيت UTC (لندن في الشتا) الساعة ٢٣:٣٠ يوم
  /// ٢٤ ديسمبر، يعني القاهرة (UTC+2) الساعة ١:٣٠ يوم ٢٥ ديسمبر.
  final DateTime phoneNow = DateTime.utc(2026, 12, 24, 23, 30);

  Future<void> pumpScreen(WidgetTester tester, DateTime Function() clock) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final PrayerController prayers = PrayerController(service: okService());
    await prayers.load();
    // المدينة المختارة الافتراضية هي القاهرة، وتوقيتها مختلف عن توقيت الموبايل.
    expect(prayers.location.timeZone, 'Africa/Cairo');
    expect(prayers.times, isNotNull);
    await tester.pumpWidget(MaterialApp(
      home: PrayerTimesScreen(prayers: prayers, clock: clock),
    ));
    await tester.pump();
  }

  testWidgets('الصلاة الجاية والتاريخ على ساعة المدينة، مش ساعة الموبايل', (
    WidgetTester tester,
  ) async {
    await pumpScreen(tester, () => phoneNow);

    // القاهرة دلوقتي ١:٣٠ يوم ٢٥ ديسمبر، فالجاية الفجر ٥:١٤، باقي ٣ ساعة و٤٤ دقيقة.
    expect(
      find.text('الصلاة الجاية: الفجر · ٥:١٤ ص · باقي ٣ ساعة و٤٤ دقيقة'),
      findsOneWidget,
    );
    // والموبايل لسه على ٢٤ ديسمبر، فالتاريخ لازم يكون تاريخ المدينة.
    expect(find.text('الجمعة ٢٥ ديسمبر ٢٠٢٦'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('العد التنازلي بيتحدّث لوحده كل دقيقة والشاشة مفتوحة', (
    WidgetTester tester,
  ) async {
    DateTime now = phoneNow;
    await pumpScreen(tester, () => now);

    expect(
      find.text('الصلاة الجاية: الفجر · ٥:١٤ ص · باقي ٣ ساعة و٤٤ دقيقة'),
      findsOneWidget,
    );

    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));

    expect(
      find.text('الصلاة الجاية: الفجر · ٥:١٤ ص · باقي ٣ ساعة و٤٣ دقيقة'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
