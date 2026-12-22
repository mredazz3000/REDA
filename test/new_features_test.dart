import 'package:flutter/services.dart' show MethodCall, SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/duas/duas_data.dart';
import 'package:reda/features/duas/duas_screen.dart';
import 'package:reda/features/hijri/hijri_calendar_screen.dart';
import 'package:reda/features/prayer/prayer_controller.dart';
import 'package:reda/features/ramadan/ramadan_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

/// بيدوس على أداة في تبويب «المزيد».
Future<void> openTool(WidgetTester tester, String label) async {
  await tapTab(tester, 'المزيد');
  final Finder tile = find.text(label);
  await tester.ensureVisible(tile.first);
  await tester.pump();
  await tester.tap(tile.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

Future<PrayerController> buildController({required bool ok}) async {
  final PrayerController controller =
      PrayerController(service: ok ? okService() : failingService());
  await controller.refresh();
  return controller;
}

Future<void> pumpRamadan(
  WidgetTester tester, {
  required PrayerController prayers,
  required DateTime today,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: RamadanScreen(prayers: prayers, today: today),
    ),
  );
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  group('الأدوات الجديدة بتفتح شاشات حقيقية', () {
    testWidgets('التقويم الهجري بيفتح تقويم حقيقي مش «قريبًا»', (
      WidgetTester tester,
    ) async {
      await pumpReda(tester);
      await openTool(tester, 'التقويم الهجري');

      expect(find.byType(HijriCalendarScreen), findsOneWidget);
      expect(find.text('النهاردة'), findsOneWidget);
      expect(find.text('تقويم أم القرى'), findsOneWidget);
      // مفيش شرح «قريبًا» في الصفحة.
      expect(find.textContaining('بيتجهّز'), findsNothing);

      await disposeReda(tester);
    });

    testWidgets('الأدعية بتفتح نصوص حقيقية بمرجعها', (WidgetTester tester) async {
      await pumpReda(tester);
      await openTool(tester, 'الأدعية');

      expect(find.byType(DuasScreen), findsOneWidget);
      expect(find.text('دعاء الهم والحزن'), findsOneWidget);
      expect(find.textContaining('صحيح البخاري، حديث ٦٣٦٩'), findsOneWidget);

      await disposeReda(tester);
    });

    testWidgets('رمضان بيفتح شاشة حقيقية فيها عدّاد', (WidgetTester tester) async {
      await pumpReda(tester);
      await openTool(tester, 'رمضان');

      expect(find.byType(RamadanScreen), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ramadanHero')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ramadanCountdown')), findsOneWidget);

      await disposeReda(tester);
    });
  });

  group('شاشة الأدعية', () {
    testWidgets('التنقّل بين المجموعات بيغيّر النصوص', (WidgetTester tester) async {
      await pumpReda(tester);
      await openTool(tester, 'الأدعية');

      expect(find.text('دعاء الهم والحزن'), findsOneWidget);

      // الشرايح أفقية، فبنسحب الشريط لحد ما شريحة الاستغفار تبان.
      final Finder chips = find.byType(ListView).first;
      await tester.drag(chips, const Offset(-260, 0));
      await tester.pump(const Duration(milliseconds: 200));

      final Finder istighfarChip =
          find.byKey(const ValueKey<String>('duaCategory-istighfar'));
      expect(istighfarChip, findsOneWidget);
      await tester.tap(istighfarChip);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('دعاء الهم والحزن'), findsNothing);
      expect(find.text('سيد الاستغفار'), findsOneWidget);
      expect(find.textContaining('صحيح البخاري، حديث ٦٣٠٦'), findsOneWidget);

      await disposeReda(tester);
    });

    testWidgets('زرار النسخ بينسخ النص فعلاً', (WidgetTester tester) async {
      // بنعمل محاكاة للحافظة عشان نتأكد إن الزرار بينادي عليها فعلاً.
      final List<MethodCall> clipboardCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') clipboardCalls.add(call);
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));

      await pumpReda(tester);
      await openTool(tester, 'الأدعية');

      await tester.tap(find.byTooltip('نسخ الدعاء').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('اتنسخ الدعاء.'), findsOneWidget);
      expect(clipboardCalls, hasLength(1));
      expect(
        (clipboardCalls.single.arguments as Map<Object?, Object?>)['text'],
        kDuaCategories.first.items.first.text,
      );

      await disposeReda(tester);
    });
  });

  group('شاشة رمضان', () {
    testWidgets('جوه رمضان: اليوم وأوقات السحور والإفطار من المواقيت', (
      WidgetTester tester,
    ) async {
      final PrayerController prayers = await buildController(ok: true);
      // ٢٠ فبراير ٢٠٢٦ = ٣ رمضان ١٤٤٧.
      await pumpRamadan(tester, prayers: prayers, today: DateTime(2026, 2, 20));

      expect(find.text('اليوم ٣ من رمضان'), findsOneWidget);
      expect(find.text('باقي ٢٧ يوم من الشهر'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ramadanSuhoor')), findsOneWidget);
      expect(find.text('٥:١٤ ص'), findsOneWidget);
      expect(find.text('٥:٠٠ م'), findsOneWidget);
    });

    testWidgets('العشر الأواخر بتظهر في الليالي الوترية', (WidgetTester tester) async {
      final PrayerController prayers = await buildController(ok: true);
      // ١٢ مارس ٢٠٢٦ = ٢٣ رمضان ١٤٤٧.
      await pumpRamadan(tester, prayers: prayers, today: DateTime(2026, 3, 12));

      expect(find.byKey(const ValueKey<String>('ramadanLastTen')), findsOneWidget);
      expect(find.textContaining('ليلة وترية'), findsOneWidget);
    });

    testWidgets('قبل رمضان: عدّاد وتاريخ، ومن غير أوقات صيام', (
      WidgetTester tester,
    ) async {
      final PrayerController prayers = await buildController(ok: true);
      await pumpRamadan(tester, prayers: prayers, today: DateTime(2026, 12, 22));

      expect(find.text('باقي ٤٨ يوم'), findsOneWidget);
      expect(find.textContaining('٨ فبراير ٢٠٢٧'), findsWidgets);
      expect(find.byKey(const ValueKey<String>('ramadanFasting')), findsNothing);
      expect(find.byKey(const ValueKey<String>('ramadanSuhoor')), findsNothing);
    });

    testWidgets('بعد رمضان: بيقول خلص وبيعدّ لللي جاي', (WidgetTester tester) async {
      final PrayerController prayers = await buildController(ok: true);
      await pumpRamadan(tester, prayers: prayers, today: DateTime(2026, 4, 1));

      expect(find.text('باقي ٣١٣ يوم'), findsOneWidget);
      expect(find.textContaining('على رمضان اللي جاي'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ramadanSuhoor')), findsNothing);
    });

    testWidgets('لو المواقيت مش متاحة، بيقول كده بدل ما يخترع وقت', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final PrayerController prayers = await buildController(ok: false);
      await pumpRamadan(tester, prayers: prayers, today: DateTime(2026, 2, 20));

      expect(
        find.byKey(const ValueKey<String>('ramadanFastingUnavailable')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('ramadanSuhoor')), findsNothing);
      expect(find.text('جرّب تاني'), findsOneWidget);
    });
  });
}
