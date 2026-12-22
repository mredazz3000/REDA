import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/features/circles/circles_screen.dart';
import 'package:reda/features/fajr/fajr_screen.dart';
import 'package:reda/features/guide/guide_screen.dart';
import 'package:reda/features/qibla/qibla_screen.dart';

import 'test_helpers.dart';

Future<void> openTool(WidgetTester tester, String label) async {
  await tapTab(tester, 'المزيد');
  final Finder tile = find.text(label);
  await tester.ensureVisible(tile.first);
  await tester.pump();
  await tester.tap(tile.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('أداة مش جاهزة بتفتح شاشة «قريبًا» بشرح، مش صفحة فاضية', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);
    await openTool(tester, 'الخلفيات الإسلامية');

    expect(find.text('قريبًا'), findsWidgets);
    expect(find.textContaining('خلفيات أنيقة'), findsOneWidget);

    // مفيش أي زر بيدّعي إنه بينفّذ حاجة.
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(FilledButton), findsNothing);

    await disposeReda(tester);
  });

  testWidgets('أداة القبلة بقت شاشة حقيقية، مش شاشة «يحتاج صلاحية»', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);

    // مفيش أي طلب صلاحية وقت تشغيل التطبيق نفسه.
    expect(find.textContaining('صلاحية الموقع'), findsNothing);

    await openTool(tester, 'اتجاه القبلة');

    expect(find.byType(QiblaScreen), findsOneWidget);
    expect(
      find.descendant(of: find.byType(QiblaScreen), matching: find.text('يحتاج صلاحية')),
      findsNothing,
    );

    await disposeReda(tester);
  });

  testWidgets('أداة منبه الفجر بقت شاشة حقيقية بتقول حالة المنبه', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);
    await openTool(tester, 'منبه الفجر');

    expect(find.byType(FajrScreen), findsOneWidget);
    expect(
      find.descendant(of: find.byType(FajrScreen), matching: find.text('يحتاج صلاحية')),
      findsNothing,
    );

    await disposeReda(tester);
  });

  testWidgets('الأداة الجاهزة بتفتح شاشتها الحقيقية', (WidgetTester tester) async {
    await pumpReda(tester);
    await openTool(tester, 'السبحة الإلكترونية');

    expect(find.text('السبحة الإلكترونية'), findsWidgets);
    expect(find.text('اضغط'), findsOneWidget);

    // الضغط بيزوّد العداد فعلاً.
    await tester.tap(find.text('اضغط'));
    await tester.pump();
    expect(find.text('١'), findsOneWidget);

    await disposeReda(tester);
  });

  testWidgets('الحلقات: معاينة واضحة، بدون أسماء وهمية، والحجز مش مفعّل', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);
    await tapTab(tester, 'الحلقات');

    expect(find.byType(CirclesScreen), findsOneWidget);
    expect(find.textContaining('معاينة الواجهة'), findsOneWidget);
    expect(find.text('مفيش حلقات حقيقية لسه'), findsOneWidget);

    // ٣٠ جزء في المعاينة، كلهم «متاح» بدون أسماء.
    expect(find.text('الجزء ١'), findsOneWidget);
    expect(find.text('الجزء ٣٠'), findsOneWidget);

    // زر الإنشاء بيفتح شرح، مش بينشئ حلقة وهمية.
    await tester.dragUntilVisible(
      find.text('إنشاء حلقة'),
      find.descendant(of: find.byType(CirclesScreen), matching: find.byType(ListView)).first,
      const Offset(0, -220),
    );
    await tester.pump();
    await tester.tap(find.text('إنشاء حلقة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.textContaining('نظام المزامنة'), findsWidgets);

    await disposeReda(tester);
  });

  testWidgets('مرشدك رضا: المكان محجوز، والشخصية مش معروضة كإنها جاهزة', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);
    await tester.tap(find.byKey(const ValueKey<String>('homeGuideCard')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(GuideScreen), findsOneWidget);
    expect(find.text('المكان ده محجوز للمرشد'), findsOneWidget);
    expect(find.text('قريبًا'), findsWidgets);

    await disposeReda(tester);
  });
}
