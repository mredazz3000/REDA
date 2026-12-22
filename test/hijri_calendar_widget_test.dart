import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/hijri/hijri_calendar_screen.dart';
import 'package:reda/features/hijri/islamic_occasions.dart';

/// بيبني شاشة التقويم لوحدها بتاريخ ثابت.
Future<void> pumpCalendar(WidgetTester tester, {DateTime? today}) async {
  // شاشة طويلة عشان كل المحتوى (الشهر + المناسبات) يتبني في الاختبار.
  tester.view.physicalSize = const Size(1080, 4200);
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
      home: HijriCalendarScreen(today: today ?? DateTime(2026, 12, 22)),
    ),
  );
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  testWidgets('الشهر الهجري بيعرض اسمه وأيامه، والنهاردة معلّمة', (
    WidgetTester tester,
  ) async {
    await pumpCalendar(tester);

    // ٢٢ ديسمبر ٢٠٢٦ = ١٣ رجب ١٤٤٨ هـ.
    expect(find.text('رجب ١٤٤٨ هـ'), findsOneWidget);
    expect(find.textContaining('١٣ رجب ١٤٤٨ هـ'), findsOneWidget);
    expect(find.text('النهاردة'), findsOneWidget);

    // رجب ١٤٤٨ ٣٠ يوم (زي ما الـAPI بيقول)، فآخر يوم في الشهر هو ٣٠.
    expect(find.byKey(const ValueKey<String>('hijriDay-1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('hijriDay-30')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('hijriDay-31')), findsNothing);
  });

  testWidgets('التنقّل بين الشهور بيغيّر الشهر، والرجوع للنهاردة بيرجّعك', (
    WidgetTester tester,
  ) async {
    await pumpCalendar(tester);

    await tester.tap(find.byKey(const ValueKey<String>('hijriNext')));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('شعبان ١٤٤٨ هـ'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('hijriPrev')));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byKey(const ValueKey<String>('hijriPrev')));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('جمادى الآخرة ١٤٤٨ هـ'), findsOneWidget);

    // زر «ارجع للنهاردة» بيرجّع لشهر النهاردة.
    expect(find.byKey(const ValueKey<String>('hijriToday')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('hijriToday')));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('رجب ١٤٤٨ هـ'), findsOneWidget);
  });

  testWidgets('مناسبات الشهر بتظهر في القايمة', (WidgetTester tester) async {
    // ١٨ فبراير ٢٠٢٦ = ١ رمضان ١٤٤٧ هـ.
    await pumpCalendar(tester, today: DateTime(2026, 2, 18));

    expect(find.text('رمضان ١٤٤٧ هـ'), findsOneWidget);
    expect(find.text('مناسبات الشهر'), findsOneWidget);
    expect(find.text('أول رمضان'), findsOneWidget);
    expect(find.text('العشر الأواخر من رمضان'), findsOneWidget);
  });

  testWidgets('الضغط على يوم بيفتح تفاصيله بالتاريخين', (WidgetTester tester) async {
    await pumpCalendar(tester);

    await tester.tap(find.byKey(const ValueKey<String>('hijriDay-13')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('الثلاثاء ١٣ رجب ١٤٤٨ هـ'), findsWidgets);
    expect(find.text('الثلاثاء ٢٢ ديسمبر ٢٠٢٦'), findsWidgets);

    // الشيت بيقول كمان إيه اللي جاي بعد اليوم ده.
    expect(find.text('أقرب مناسبة بعد اليوم ده'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('nextOccasionTitle')), findsOneWidget);
    expect(find.text('الإسراء والمعراج'), findsWidgets);
    expect(find.textContaining('بعد ١٤ يوم'), findsOneWidget);
  });

  testWidgets('يوم عرفة بيظهر كمناسبة في ذي الحجة', (WidgetTester tester) async {
    // ١٥ مايو ٢٠٢٧ = ٩ ذو الحجة ١٤٤٨ هـ.
    await pumpCalendar(tester, today: DateTime(2027, 5, 15));

    expect(find.text('ذو الحجة ١٤٤٨ هـ'), findsOneWidget);
    expect(find.text('يوم عرفة'), findsOneWidget);
    expect(find.text('عيد الأضحى'), findsOneWidget);
  });

  testWidgets('كل مناسبة ليها تاريخ صحيح ووصف مش فاضي', (WidgetTester tester) async {
    for (final IslamicOccasion occasion in kIslamicOccasions) {
      expect(occasion.month, inInclusiveRange(1, 12));
      expect(occasion.day, inInclusiveRange(1, 30));
      expect(occasion.title.trim(), isNotEmpty);
      expect(occasion.description.trim(), isNotEmpty);
      if (occasion.endDay != null) {
        expect(occasion.endDay, greaterThanOrEqualTo(occasion.day));
      }
    }
    expect(occasionsOn(12, 9).map((IslamicOccasion o) => o.title),
        contains('يوم عرفة'));
    expect(occasionsOn(12, 9).map((IslamicOccasion o) => o.title),
        contains('عشر ذي الحجة'));
    expect(occasionsOn(3, 3), isEmpty);
  });
}
