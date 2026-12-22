import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/features/adhkar/adhkar_screen.dart';
import 'package:reda/features/circles/circles_screen.dart';
import 'package:reda/features/more/more_screen.dart';
import 'package:reda/quran/quran_home_screen.dart';
import 'package:reda/features/shell/root_shell.dart';

import 'test_helpers.dart';

int stackIndex(WidgetTester tester) =>
    tester.widget<IndexedStack>(find.byType(IndexedStack)).index ?? 0;

void main() {
  testWidgets('الأقسام الخمسة موجودة في شريط التنقل', (WidgetTester tester) async {
    await pumpReda(tester);

    expect(find.byType(RedaNavBar), findsOneWidget);
    for (final String label in <String>['الرئيسية', 'القرآن', 'الأذكار', 'خاتمة قرآن', 'المزيد']) {
      expect(
        find.descendant(of: find.byType(RedaNavBar), matching: find.text(label)),
        findsOneWidget,
        reason: 'القسم $label مش موجود في شريط التنقل',
      );
    }

    await disposeReda(tester);
  });

  testWidgets('التنقل بين كل الأقسام بيشتغل بدون أخطاء', (WidgetTester tester) async {
    await pumpReda(tester);
    expect(stackIndex(tester), 0);

    await tapTab(tester, 'القرآن');
    expect(stackIndex(tester), 1);
    expect(find.byType(QuranHomeScreen), findsOneWidget);

    await tapTab(tester, 'الأذكار');
    expect(stackIndex(tester), 2);
    expect(find.byType(AdhkarScreen), findsOneWidget);

    await tapTab(tester, 'خاتمة قرآن');
    expect(stackIndex(tester), 3);
    expect(find.byType(CirclesScreen), findsOneWidget);

    await tapTab(tester, 'المزيد');
    expect(stackIndex(tester), 4);
    expect(find.byType(MoreScreen), findsOneWidget);

    await tapTab(tester, 'الرئيسية');
    expect(stackIndex(tester), 0);

    // مفيش أي استثناء اترمي خلال الرحلة كلها.
    expect(tester.takeException(), isNull);

    await disposeReda(tester);
  });

  testWidgets('روابط الرئيسية السريعة بتفتح الأقسام الصح', (WidgetTester tester) async {
    await pumpReda(tester);

    await tester.tap(find.text('القرآن').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(stackIndex(tester), 1);

    await tapTab(tester, 'الرئيسية');
    await tester.tap(find.text('الأذكار').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(stackIndex(tester), 2);

    await disposeReda(tester);
  });
}
