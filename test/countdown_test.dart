import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/features/home/countdown_pill.dart';
import 'package:reda/main.dart';

import 'test_helpers.dart';

/// بيحوّل الأرقام العربية-الهندية لرقم عادي، عشان نتحقق من النص المعروض.
int arabicToInt(String value) {
  const String digits = '٠١٢٣٤٥٦٧٨٩';
  final StringBuffer buffer = StringBuffer();
  for (final int rune in value.runes) {
    final int index = digits.indexOf(String.fromCharCode(rune));
    if (index >= 0) buffer.write(index);
  }
  return int.tryParse(buffer.toString()) ?? -1;
}

/// بيطلّع عدد الدقايق من نص العد التنازلي.
int minutesPart(String text) {
  final RegExpMatch? withHours = RegExp(r'ساعة و(\S+) دقيقة').firstMatch(text);
  if (withHours != null) return arabicToInt(withHours.group(1)!);
  final RegExpMatch? onlyMinutes = RegExp(r'(?:باقي |^)(\S+) دقيقة').firstMatch(text);
  if (onlyMinutes != null) return arabicToInt(onlyMinutes.group(1)!);
  return 0; // «X ساعة» من غير دقايق
}

Widget wrap(Widget child) => MaterialApp(
      home: Scaffold(backgroundColor: Colors.black, body: Center(child: child)),
    );

void main() {
  group('حساب العد التنازلي', () {
    test('الساعة ٣:٠٥ مع فجر ٥:١٤ = ساعتين و٩ دقايق، مش ٩٩ دقيقة', () {
      final NextPrayer? next = nextPrayer(kTestTimings, nowMinutes: 3 * 60 + 5);
      expect(next!.key, 'Fajr');
      expect(next.minutesLeft, 129);
      final String text = countdownText(next.minutesLeft);
      expect(text, 'باقي ٢ ساعة و٩ دقيقة');
      expect(minutesPart(text), 9);
    });

    test('دقايق العد التنازلي دايمًا بين ٠ و٥٩، على مدار اليوم كله', () {
      for (int minute = 0; minute < 24 * 60; minute++) {
        final NextPrayer? next = nextPrayer(kTestTimings, nowMinutes: minute.toDouble());
        expect(next, isNotNull, reason: 'الدقيقة $minute');
        expect(
          next!.minutesLeft,
          inInclusiveRange(0, 24 * 60),
          reason: 'الدقيقة $minute رجّعت ${next.minutesLeft}',
        );
        final String text = countdownText(next.minutesLeft);
        expect(
          minutesPart(text),
          inInclusiveRange(0, 59),
          reason: 'الدقيقة $minute طلّعت "$text"',
        );
      }
    });

    test('مفيش عد تنازلي بالسالب', () {
      for (final int minutes in <int>[-120, -1, 0, 1, 59, 60, 61, 1439, 1440]) {
        final String text = countdownText(minutes);
        expect(text.contains('-'), isFalse, reason: 'النص "$text"');
        expect(minutesPart(text), inInclusiveRange(0, 59), reason: 'النص "$text"');
      }
    });
  });

  group('العدّاد على الشاشة', () {
    testWidgets('بيعرض دقايق أقل من ٦٠ في أي لحظة', (WidgetTester tester) async {
      final DateTime instant = DateTime(2026, 12, 22, 3, 5);
      for (final int minutes in <int>[1, 9, 59, 60, 61, 129, 599, 1439]) {
        await tester.pumpWidget(
          wrap(
            CountdownPill(
              minutesLeft: minutes,
              onElapsed: () {},
              clock: () => instant,
            ),
          ),
        );
        final Text text = tester.widget<Text>(find.byType(Text).last);
        final String value = text.data!;
        expect(value, remainingText(minutes), reason: 'الدقايق $minutes');
        expect(minutesPart(value), inInclusiveRange(0, 59), reason: 'النص "$value"');
      }
    });

    testWidgets('لما الوقت يخلص بيقول الوقت دخل ومش بيعرض ٢٤ ساعة', (
      WidgetTester tester,
    ) async {
      int elapsedCalls = 0;
      final DateTime instant = DateTime(2026, 12, 22, 5, 14);
      await tester.pumpWidget(
        wrap(
          CountdownPill(
            minutesLeft: 0,
            onElapsed: () => elapsedCalls++,
            clock: () => instant,
          ),
        ),
      );

      expect(find.text('الوقت دخل'), findsOneWidget);
      expect(find.text('الصلاة دخلت'), findsOneWidget);
      expect(find.textContaining('٢٤ ساعة'), findsNothing);

      // مؤقت العدّاد بيشتغل كل ٢٠ ثانية، وبيبلّغ الأب مرة واحدة بس.
      await tester.pump(const Duration(seconds: 21));
      expect(elapsedCalls, 1);
      await tester.pump(const Duration(seconds: 21));
      expect(elapsedCalls, 1);
    });

    testWidgets('بينقص لوحده كل ما تعدّي دقيقة', (WidgetTester tester) async {
      final DateTime start = DateTime(2026, 12, 22, 3, 5);
      DateTime now = start;
      await tester.pumpWidget(
        wrap(
          CountdownPill(
            minutesLeft: 129,
            onElapsed: () {},
            clock: () => now,
          ),
        ),
      );
      expect(find.text('باقي على الصلاة'), findsOneWidget);
      expect(find.text('٢ ساعة و٩ دقيقة'), findsOneWidget);

      now = start.add(const Duration(minutes: 1));
      await tester.pump(const Duration(seconds: 21));
      expect(find.text('٢ ساعة و٨ دقيقة'), findsOneWidget);

      now = start.add(const Duration(minutes: 129));
      await tester.pump(const Duration(seconds: 21));
      expect(find.text('الوقت دخل'), findsOneWidget);
    });
  });
}
