import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('التطبيق بيبني وبيعرض اسم REDA', (WidgetTester tester) async {
    await pumpReda(tester);

    expect(find.text('REDA'), findsOneWidget);
    expect(find.text('رضا'), findsOneWidget);
    expect(find.text('الصلاة القادمة'), findsOneWidget);

    await disposeReda(tester);
  });

  testWidgets('الصلاة الجاية بتظهر، والشروق مش منها', (WidgetTester tester) async {
    await pumpReda(tester);

    // الشروق بيظهر مرة واحدة بس: في صف المواقيت. لو كان اتعرض كصلاة جاية
    // كان هيظهر مرتين.
    expect(find.text('الشروق'), findsOneWidget);

    // والبطاقة الكبيرة فيها واحدة من الصلوات الخمس.
    final Iterable<String> prayers = <String>['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
    final bool heroShowsAPrayer =
        prayers.any((String name) => find.text(name).evaluate().isNotEmpty);
    expect(heroShowsAPrayer, isTrue);

    await disposeReda(tester);
  });

  testWidgets('صفحة المواقيت بتعرض الأوقات الستة كاملة', (WidgetTester tester) async {
    await pumpReda(tester);

    // من الرئيسية: «كل الأدوات» ثم «أوقات الصلاة».
    await tapTab(tester, 'المزيد');
    await tester.tap(find.text('أوقات الصلاة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    for (final String name in <String>['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء']) {
      expect(find.text(name), findsWidgets, reason: 'الوقت $name مش ظاهر');
    }
    expect(find.text('٥:١٤ ص'), findsOneWidget);
    expect(find.text('٦:٤٧ ص'), findsOneWidget);
    expect(find.text('مش صلاة'), findsOneWidget);

    await disposeReda(tester);
  });

  testWidgets('بدون إنترنت، الرئيسية بتشرح المشكلة بدل ما تفضل فاضية', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester, service: failingService());

    expect(find.text('الخادم رد بخطأ 500.'), findsOneWidget);
    expect(find.text('جرّب تاني'), findsOneWidget);

    await disposeReda(tester);
  });

  testWidgets('بطاقة المرشد بتظهر في الرئيسية وممكن تختفي من الإعدادات', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);

    expect(find.byKey(const ValueKey<String>('homeGuideCard')), findsOneWidget);

    // إخفاء المرشد من الإعدادات.
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('إظهار مرشدك رضا'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // رجوع للرئيسية.
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byKey(const ValueKey<String>('homeGuideCard')), findsNothing);

    await disposeReda(tester);
  });
}
