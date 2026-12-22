import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/fasting/fasting_logic.dart';
import 'package:reda/features/fasting/fasting_models.dart';
import 'package:reda/features/fasting/fasting_screen.dart';
import 'package:reda/features/fasting/fasting_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

/// بيفتح شاشة لوحدها بنفس الثيم والاتجاه بتاع التطبيق.
Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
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
      home: screen,
    ),
  );
  await tester.pump(const Duration(milliseconds: 120));
}

Future<FastingStore> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return FastingStore.instance();
}

void main() {
  group('مفاتيح الأيام', () {
    test('المفتاح بيتكتب ويتقرأ زي ما هو', () {
      final DateTime day = DateTime(2026, 12, 5);
      expect(fastingDateKey(day), '2026-12-05');
      expect(parseFastingDate('2026-12-05'), day);
    });

    test('التاريخ الغلط بيترفض بدل ما يتحوّل ليوم تاني', () {
      expect(parseFastingDate('2026-02-31'), isNull);
      expect(parseFastingDate('2026-13-01'), isNull);
      expect(parseFastingDate('مش تاريخ'), isNull);
      expect(parseFastingDate('2026-12'), isNull);
    });
  });

  group('التخزين المحلي', () {
    test('اليوم بيفضل محفوظ بعد ما نقفل التطبيق ونفتحه تاني', () async {
      final FastingStore first = await freshStore();
      await first.setEntry(
        DateTime(2026, 12, 21),
        state: FastingState.fasted,
        note: 'يوم عادي',
      );

      // متجر جديد من نفس التخزين = إعادة تشغيل التطبيق.
      final FastingStore second = FastingStore(await SharedPreferences.getInstance());
      final FastingEntry? entry = second.entryFor(DateTime(2026, 12, 21));
      expect(entry, isNotNull);
      expect(entry!.state, FastingState.fasted);
      expect(entry.note, 'يوم عادي');
    });

    test('«ما صمتش لسبب» بيحفظ السبب، وباقي الحالات مش بتحفظ سبب', () async {
      final FastingStore store = await freshStore();
      await store.setEntry(
        DateTime(2026, 12, 20),
        state: FastingState.exempt,
        reason: FastingReason.travel,
      );
      await store.setEntry(DateTime(2026, 12, 19), state: FastingState.fasted, reason: FastingReason.illness);

      expect(store.entryFor(DateTime(2026, 12, 20))!.reason, FastingReason.travel);
      expect(store.entryFor(DateTime(2026, 12, 19))!.reason, isNull);
    });

    test('مسح تسجيل يوم بيكتب «cleared» وبيشيله من العدّاد من غير ما يمسح المفتاح', () async {
      final FastingStore store = await freshStore();
      await store.setEntry(DateTime(2026, 12, 18), state: FastingState.missed);
      expect(store.recordedCount, 1);

      await store.clearEntry(DateTime(2026, 12, 18));

      final FastingEntry? entry = store.entryFor(DateTime(2026, 12, 18));
      expect(entry, isNotNull);
      expect(entry!.state, FastingState.cleared);
      expect(entry.isRecorded, isFalse);
      expect(store.recordedCount, 0);
      // المفتاح لسه موجود عشان المزامنة ما تعتبرهوش يوم ضايع.
      expect(store.storedCount, 1);
    });

    test('الشكل المحفوظ هو اللي اتفقنا عليه مع المزامنة', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final FastingStore store = FastingStore(
        await SharedPreferences.getInstance(),
        clock: () => DateTime(2026, 12, 22, 9, 30),
      );
      await store.setEntry(DateTime(2026, 12, 22), state: FastingState.fasted);

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> days =
          jsonDecode(prefs.getString('fasting.days')!) as Map<String, dynamic>;
      final Map<String, dynamic> stamps =
          jsonDecode(prefs.getString('fasting.stamps')!) as Map<String, dynamic>;

      expect(days, <String, dynamic>{'2026-12-22': 'fasted'});
      expect(stamps['2026-12-22'], DateTime(2026, 12, 22, 9, 30).millisecondsSinceEpoch);
    });

    test('كل تعديل بيزوّد ختم وقت اليوم، حتى لو الحالة هي هي', () async {
      DateTime now = DateTime(2026, 12, 22, 9);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final FastingStore store =
          FastingStore(await SharedPreferences.getInstance(), clock: () => now);
      await store.setEntry(DateTime(2026, 12, 22), state: FastingState.fasted);
      final int first = store.entryFor(DateTime(2026, 12, 22))!.editedAt.millisecondsSinceEpoch;

      now = DateTime(2026, 12, 22, 10);
      await store.setEntry(DateTime(2026, 12, 22), state: FastingState.fasted);
      final int second = store.entryFor(DateTime(2026, 12, 22))!.editedAt.millisecondsSinceEpoch;

      expect(second, greaterThan(first));
    });

    test('بيقرأ الشكل اللي جاي من جهاز تاني', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'fasting.days': jsonEncode(<String, String>{
          '2026-03-01': 'fasted',
          '2026-03-02': 'missed',
          '2026-03-03': 'exempt',
          '2026-03-04': 'cleared',
          '2026-03-05': 'حالة مش معروفة',
        }),
        'fasting.stamps': jsonEncode(<String, int>{
          '2026-03-01': 1772345678901,
          '2026-03-02': 1772345699000,
        }),
      });
      final FastingStore store = await FastingStore.instance();

      expect(store.entryFor(DateTime(2026, 3, 1))!.state, FastingState.fasted);
      expect(store.entryFor(DateTime(2026, 3, 1))!.editedAt.millisecondsSinceEpoch, 1772345678901);
      expect(store.entryFor(DateTime(2026, 3, 2))!.state, FastingState.missed);
      // «معفى» من غير تفاصيل محلية بيفضل معفى بلا سبب محدد.
      expect(store.entryFor(DateTime(2026, 3, 3))!.state, FastingState.exempt);
      expect(store.entryFor(DateTime(2026, 3, 4))!.isRecorded, isFalse);
      // الحالة اللي مش معروفة بتتجاهل بدل ما نخترع ليها معنى.
      expect(store.entryFor(DateTime(2026, 3, 5)), isNull);
      expect(store.recordedCount, 3);
    });

    test('بيانات تالفة في التخزين مش بتكسر السجل', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        FastingStore.daysKey: 'مش JSON أصلاً',
      });
      final FastingStore store = await FastingStore.instance();
      expect(store.recordedCount, 0);
    });
  });

  group('الشبكة والملخصات', () {
    test('شبكة الشهر بتبدأ من عمود اليوم الأول وبتضم كل الأيام', () {
      final DateTime month = DateTime(2026, 12, 1);
      final List<DateTime?> cells = fastingMonthGrid(month);
      final int blanks = fastingWeekdayColumn(month);
      expect(blanks, (month.weekday + 1) % 7);
      expect(cells.take(blanks).every((DateTime? day) => day == null), isTrue);
      expect(cells[blanks], DateTime(2026, 12, 1));
      expect(cells.whereType<DateTime>().length, daysInMonth(month));
      expect(cells.last, DateTime(2026, 12, 31));
    });

    test('الأسبوع بيبدأ بالسبت', () {
      // ٢٦ ديسمبر ٢٠٢٦ سبت.
      expect(fastingWeekdayColumn(DateTime(2026, 12, 26)), 0);
      expect(kFastingWeekdays.first, 'السبت');
    });

    test('الملخص بيفصل بين الحالات، والأيام المش مسجلة مش بتتحسب', () {
      final DateTime stamp = DateTime(2026, 12, 4, 9);
      final List<FastingEntry> entries = <FastingEntry>[
        FastingEntry(date: DateTime(2026, 12, 1), state: FastingState.fasted, editedAt: stamp),
        FastingEntry(date: DateTime(2026, 12, 2), state: FastingState.fasted, editedAt: stamp),
        FastingEntry(
          date: DateTime(2026, 12, 3),
          state: FastingState.exempt,
          reason: FastingReason.illness,
          editedAt: stamp,
        ),
        FastingEntry(date: DateTime(2026, 11, 30), state: FastingState.missed, editedAt: stamp),
        FastingEntry(date: DateTime(2026, 12, 4), state: FastingState.cleared, editedAt: stamp),
      ];

      final FastingMonthSummary december = summarizeMonth(entries, DateTime(2026, 12, 1));
      expect(december.fasted, 2);
      expect(december.exempt, 1);
      expect(december.notFasted, 0);
      expect(december.recorded, 3);

      final FastingTotals totals = summarizeTotals(entries);
      expect(totals.fasted, 2);
      expect(totals.notFasted, 1);
      expect(totals.exempt, 1);
      // اليوم الممسوح مش بيتحسب لا صيام ولا فطر.
      expect(totals.recorded, 4);
    });

    test('الأيام المستقبلية مش بتتسجل', () {
      final DateTime today = DateTime(2026, 12, 22);
      expect(isRecordableDay(DateTime(2026, 12, 22), today), isTrue);
      expect(isRecordableDay(DateTime(2026, 12, 21), today), isTrue);
      expect(isRecordableDay(DateTime(2026, 12, 23), today), isFalse);
    });

    test('عنوان الشهر بالعربي', () {
      expect(fastingMonthTitle(DateTime(2026, 12, 1)), 'ديسمبر ٢٠٢٦');
    });
  });

  group('شاشة السجل', () {
    testWidgets('تسجيل يوم بيزوّد العداد، وبيفضل بعد ما الشاشة تتقفل وتتفتح', (
      WidgetTester tester,
    ) async {
      final FastingStore store = await freshStore();
      await pumpScreen(
        tester,
        FastingScreen(store: store, today: DateTime(2026, 12, 22)),
      );

      expect(find.text('مفيش أي يوم متسجل لحد دلوقتي. دوس على أي يوم في الشهر وابدأ تسجّل.'),
          findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('fasting-day-2026-12-22')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fasting-pick-fasted')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('fasting-save')));
      await tester.pumpAndSettle();

      final Text total =
          tester.widget<Text>(find.byKey(const ValueKey<String>('fasting-total-fasted')));
      expect(total.data, '١');

      // إعادة فتح الشاشة من نفس التخزين = إعادة تشغيل التطبيق.
      final FastingStore reopened = FastingStore(await SharedPreferences.getInstance());
      await pumpScreen(
        tester,
        FastingScreen(store: reopened, today: DateTime(2026, 12, 22)),
      );
      final Text again =
          tester.widget<Text>(find.byKey(const ValueKey<String>('fasting-total-fasted')));
      expect(again.data, '١');
    });

    testWidgets('السبب بيتسجل لما تختار «ما صمتش لسبب»', (WidgetTester tester) async {
      final FastingStore store = await freshStore();
      await pumpScreen(
        tester,
        FastingScreen(store: store, today: DateTime(2026, 12, 22)),
      );

      await tester.tap(find.byKey(const ValueKey<String>('fasting-day-2026-12-20')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fasting-pick-exempt')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('fasting-reason-travel')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('fasting-save')));
      await tester.pumpAndSettle();

      final FastingEntry? entry = store.entryFor(DateTime(2026, 12, 20));
      expect(entry, isNotNull);
      expect(entry!.state, FastingState.exempt);
      expect(entry.reason, FastingReason.travel);
    });

    testWidgets('اليوم المستقبلي مش بيتفتح للتسجيل', (WidgetTester tester) async {
      final FastingStore store = await freshStore();
      await pumpScreen(
        tester,
        FastingScreen(store: store, today: DateTime(2026, 12, 22)),
      );

      await tester.tap(find.byKey(const ValueKey<String>('fasting-day-2026-12-25')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('fasting-save')), findsNothing);
      expect(store.recordedCount, 0);
    });

    testWidgets('الشاشة بتقول بصراحة إيه اللي مش بتعرفه', (WidgetTester tester) async {
      final FastingStore store = await freshStore();
      await pumpScreen(
        tester,
        FastingScreen(store: store, today: DateTime(2026, 12, 22)),
      );

      expect(find.textContaining('التطبيق مش عارف لو اليوم كان رمضان'), findsOneWidget);
      expect(find.textContaining('مفيش فتوى هنا'), findsOneWidget);
      expect(find.text('مش مسجل'), findsOneWidget);
    });

    testWidgets('التنقل بين الشهور بيوريك الشهر اللي فات', (WidgetTester tester) async {
      final FastingStore store = await freshStore();
      await pumpScreen(
        tester,
        FastingScreen(store: store, today: DateTime(2026, 12, 22)),
      );

      expect(
        tester.widget<Text>(find.byKey(const ValueKey<String>('fasting-month-title'))).data,
        'ديسمبر ٢٠٢٦',
      );
      await tester.tap(find.byKey(const ValueKey<String>('fasting-prev-month')));
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey<String>('fasting-month-title'))).data,
        'نوفمبر ٢٠٢٦',
      );
    });
  });

  group('الربط في تبويب المزيد', () {
    testWidgets('أداة «سجل الصيام» بتفتح السجل مش شاشة «قريبًا»', (
      WidgetTester tester,
    ) async {
      await pumpReda(tester);
      await tapTab(tester, 'المزيد');
      final Finder tile = find.text('سجل الصيام');
      await tester.ensureVisible(tile.first);
      await tester.pump();
      await tester.tap(tile.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(FastingScreen), findsOneWidget);
      expect(find.textContaining('مش بتسجّل أي حاجة'), findsNothing);

      await disposeReda(tester);
    });
  });
}
