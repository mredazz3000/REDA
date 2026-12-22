import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

/// أي رقم لاتيني (0-9) في نص بيظهر للمستخدم.
final RegExp kLatinDigit = RegExp(r'[0-9]');

/// كل النصوص الظاهرة في الشجرة دلوقتي.
List<String> visibleStrings(WidgetTester tester) {
  final List<String> out = <String>[];
  for (final Element element in find.byType(Text).evaluate()) {
    final Text text = element.widget as Text;
    final String? data = text.data ?? text.textSpan?.toPlainText();
    if (data != null && data.trim().isNotEmpty) out.add(data);
  }
  return out;
}

void expectNoLatinDigits(WidgetTester tester, String where) {
  for (final String value in visibleStrings(tester)) {
    expect(
      kLatinDigit.hasMatch(value),
      isFalse,
      reason: 'رقم لاتيني في نص ظاهر للمستخدم ($where): "$value"',
    );
  }
}

void main() {
  testWidgets('مفيش أرقام لاتينية في أي قسم', (WidgetTester tester) async {
    await pumpReda(tester);

    for (final String label in <String>['الرئيسية', 'القرآن', 'الأذكار', 'خاتمة قرآن', 'المزيد']) {
      await tapTab(tester, label);
      expectNoLatinDigits(tester, label);
    }

    await disposeReda(tester);
  });

  testWidgets('العدادات والشاشات الداخلية بأرقام عربية', (WidgetTester tester) async {
    await pumpReda(tester);

    // السبحة
    await tapTab(tester, 'المزيد');
    await tester.tap(find.text('السبحة الإلكترونية'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expectNoLatinDigits(tester, 'السبحة');

    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // مواقيت الصلاة
    await tester.tap(find.text('أوقات الصلاة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expectNoLatinDigits(tester, 'أوقات الصلاة');

    await disposeReda(tester);
  });

  test('الدالة اللي بتحوّل الأرقام بتشتغل صح', () {
    expect(kLatinDigit.hasMatch('باقي 2 ساعة'), isTrue);
    expect(kLatinDigit.hasMatch('باقي ٢ ساعة'), isFalse);
  });
}
