import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/features/home/home_screen.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('اتجاه الواجهة عربي من اليمين للشمال', (WidgetTester tester) async {
    await pumpReda(tester);

    final BuildContext context = tester.element(find.byType(HomeScreen));
    expect(Directionality.of(context), TextDirection.rtl);

    await disposeReda(tester);
  });

  testWidgets('كل قسم بيحافظ على الاتجاه العربي', (WidgetTester tester) async {
    await pumpReda(tester);

    for (final String label in <String>['القرآن', 'الأذكار', 'خاتمة قرآن', 'المزيد']) {
      await tapTab(tester, label);
      final BuildContext context = tester.element(find.byType(Scaffold).first);
      expect(
        Directionality.of(context),
        TextDirection.rtl,
        reason: 'القسم $label مش RTL',
      );
    }

    await disposeReda(tester);
  });
}
