import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/reda_tabs.dart';
import 'package:reda/features/home/home_screen.dart';
import 'package:reda/features/prayer/prayer_controller.dart';
import 'package:reda/features/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

/// الرئيسية بتعرض مواقيت المدينة المختارة، فالصلاة الجاية والتاريخ لازم يتقاسوا
/// على ساعة المدينة، مش على ساعة الموبايل.
void main() {
  /// لحظة واحدة ثابتة: موبايل على توقيت UTC (لندن في الشتا) الساعة ٢٣:٣٠ يوم
  /// ٢٤ ديسمبر، يعني القاهرة (UTC+2) الساعة ١:٣٠ يوم ٢٥ ديسمبر.
  final DateTime phoneNow = DateTime.utc(2026, 12, 24, 23, 30);

  testWidgets('الصلاة الجاية والتاريخ في الرئيسية على ساعة المدينة', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SettingsStore settings = await SettingsStore.instance();
    final PrayerController prayers = PrayerController(service: okService(), settings: settings);
    await prayers.load();
    // المدينة المختارة الافتراضية هي القاهرة، وتوقيتها مختلف عن توقيت الموبايل.
    expect(prayers.location.timeZone, 'Africa/Cairo');
    expect(prayers.times, isNotNull);

    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        prayers: prayers,
        settings: settings,
        onOpenTab: (RedaTab tab) {},
        clock: () => phoneNow,
      ),
    ));
    await tester.pump();

    // القاهرة دلوقتي ١:٣٠ يوم ٢٥ ديسمبر، فالجاية الفجر ٥:١٤ — باقي ٣ ساعة و٤٤ دقيقة.
    expect(find.text('الفجر'), findsWidgets);
    expect(find.text('٣ ساعة و٤٤ دقيقة'), findsOneWidget);
    // وسطر التاريخ لازم يبقى تاريخ المدينة، مش تاريخ الموبايل اللي لسه ٢٤ ديسمبر.
    expect(find.text('٢٥ ديسمبر ٢٠٢٦'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
