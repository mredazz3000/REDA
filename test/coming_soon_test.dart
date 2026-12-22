import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/widgets/reda_card.dart';
import 'package:reda/features/circles/circles_screen.dart';
import 'package:reda/features/more/more_screen.dart';
import 'package:reda/features/fajr/fajr_screen.dart';
import 'package:reda/features/mosques/mosque_screen.dart';
import 'package:reda/features/wallpapers/wallpaper_screen.dart';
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
  testWidgets('مفيش أداة في «المزيد» لسه بتفتح شاشة «قريبًا»', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);
    await tapTab(tester, 'المزيد');

    // شبكة الأدوات كلها بقت شاشات حقيقية: مفيش ولا أداة عليها شارة «قريبًا»
    // ولا «يحتاج صلاحية».
    final Finder grid = find.byType(GridView);
    expect(grid, findsOneWidget);
    expect(find.descendant(of: grid, matching: find.text('قريبًا')), findsNothing);
    expect(find.descendant(of: grid, matching: find.text('يحتاج صلاحية')), findsNothing);

    await disposeReda(tester);
  });

  testWidgets('المساجد القريبة بقت شاشة حقيقية، مش شاشة «يحتاج صلاحية»', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);

    // مفيش أي طلب صلاحية وقت تشغيل التطبيق نفسه.
    expect(find.textContaining('صلاحية الموقع'), findsNothing);

    await openTool(tester, 'المساجد القريبة');

    expect(find.byType(MosqueScreen), findsOneWidget);
    expect(
      find.descendant(of: find.byType(MosqueScreen), matching: find.text('يحتاج صلاحية')),
      findsNothing,
    );

    await disposeReda(tester);
  });

  testWidgets('الخلفيات الإسلامية بقت شاشة حقيقية بمعاينة', (WidgetTester tester) async {
    await pumpReda(tester);
    await openTool(tester, 'الخلفيات الإسلامية');

    expect(find.byType(WallpaperScreen), findsOneWidget);
    expect(find.textContaining('مرسومة بالكود'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(WallpaperScreen), matching: find.text('قريبًا')),
      findsNothing,
    );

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

  testWidgets('الحلقات: شاشة حقيقية، ومن غير نت بتقول الحقيقة مش بتدّعي', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);
    await tapTab(tester, 'خاتمة قرآن');

    expect(find.byType(CirclesScreen), findsOneWidget);

    // الشاشة حقيقية وبأقسامها، مش بانر معاينة.
    expect(find.text('ختماتي'), findsOneWidget);

    // في الاختبار مفيش Firebase متاح، فالشاشة بتقول «مفيش اتصال» بدل ما تدّعي
    // إن فيه حلقات أو تقدّم. مفيش أسماء ولا أجزاء وهمية.
    expect(find.text('مفيش اتصال بالإنترنت'), findsOneWidget);
    expect(find.text('الجزء ١'), findsNothing);
    expect(find.textContaining('معاينة'), findsNothing);

    await disposeReda(tester);
  });

  testWidgets('مرشدك رضا: «قريبًا» بس، ومفيش أي شاشة بتفتح وراه', (
    WidgetTester tester,
  ) async {
    await pumpReda(tester);

    // في الرئيسية: البطاقة ظاهرة بشارة «قريبًا» لوحدها.
    final Finder homeCard = find.byKey(const ValueKey<String>('homeGuideCard'));
    expect(homeCard, findsOneWidget);
    expect(
      find.descendant(of: homeCard, matching: find.text('قريبًا')),
      findsOneWidget,
    );

    // والضغط عليها مش بيفتح أي حاجة.
    await tester.tap(homeCard);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(homeCard, findsOneWidget);
    expect(find.byType(BackButton), findsNothing);

    // ونفس الحاجة في «المزيد»: العنصر ظاهر، والضغط مش بيفتح شاشة.
    await tapTab(tester, 'المزيد');
    final Finder moreItem = find.descendant(
      of: find.byType(MoreScreen),
      matching: find.text('مرشدك رضا'),
    );
    expect(moreItem, findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(
      find.descendant(
        of: find.ancestor(of: moreItem, matching: find.byType(RedaCard)),
        matching: find.text('قريبًا'),
      ),
      findsOneWidget,
    );

    await tester.tap(moreItem);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(moreItem, findsOneWidget);
    expect(find.byType(BackButton), findsNothing);

    await disposeReda(tester);
  });
}
