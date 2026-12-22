import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/circles/circle_models.dart';
import 'package:reda/features/circles/circle_screen.dart';
import 'package:reda/features/circles/circles_controller.dart';
import 'package:reda/features/circles/circles_repository.dart';
import 'package:reda/features/circles/circles_screen.dart';

import 'circles_test_support.dart';

Future<CirclesController> pumpCircles(
  WidgetTester tester,
  FakeCirclesRepository repo,
) async {
  final CirclesController controller = CirclesController(repository: repo);
  await controller.init();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: CirclesScreen(controller: controller),
      ),
    ),
  );
  await tester.pump();
  return controller;
}

Future<void> pumpCircleScreen(
  WidgetTester tester,
  CirclesController controller,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: CircleScreen(controller: controller, circleId: 'circle-1'),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('شاشة الحلقات بتعرض اسمك وحلقاتي والأزرار الحقيقية', (
    WidgetTester tester,
  ) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    final CirclesController controller = await pumpCircles(tester, repo);
    addTearDown(controller.dispose);

    expect(find.text('خاتمة قرآن'), findsWidgets);
    expect(find.text('ختماتي'), findsOneWidget);
    expect(find.text('إنشاء ختمة'), findsOneWidget);
    expect(find.text('انضم بكود'), findsOneWidget);
    expect(find.text('مفيش ختمات لسه. اعمل ختمة جديدة أو انضم بكود من حد.'), findsOneWidget);
  });

  testWidgets('من غير نت بتظهر رسالة صريحة إن مفيش اتصال', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(offline: true);
    final CirclesController controller = await pumpCircles(tester, repo);
    addTearDown(controller.dispose);

    expect(find.text('مفيش اتصال بالإنترنت'), findsOneWidget);
    expect(find.textContaining('باقي التطبيق'), findsOneWidget);
  });

  testWidgets('الختمة بتعرض ٣٠ جزء بأسمائهم وحالتهم', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    await repo.createCircle(name: 'ختمة رمضان', displayName: 'محمد');
    repo.claims['circle-1']![1] = const JuzSlot(
      number: 1,
      state: JuzState.reading,
      ownerUid: 'uid-me',
      ownerName: 'محمد',
    );
    repo.claims['circle-1']![2] = const JuzSlot(
      number: 2,
      state: JuzState.done,
      ownerUid: 'uid-other',
      ownerName: 'أحمد',
    );
    final CirclesController controller = CirclesController(repository: repo);
    await controller.init();
    addTearDown(controller.dispose);

    await pumpCircleScreen(tester, controller);

    expect(find.text('الجزء ١'), findsOneWidget);
    expect(find.text('محمد'), findsWidgets);
    // صاحب الجزء مش عضو في الحلقة، فالشاشة بتوضّح إنه خرج.
    expect(find.textContaining('أحمد'), findsOneWidget);
    expect(find.textContaining('خلصت'), findsWidgets);
    expect(find.textContaining('٪'), findsWidgets);
  });

  testWidgets('الضغط على جزء متاح بيحجزه فعلاً وباسمك', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    await repo.createCircle(name: 'ختمة', displayName: 'محمد');
    final CirclesController controller = CirclesController(repository: repo);
    await controller.init();
    addTearDown(controller.dispose);

    await pumpCircleScreen(tester, controller);

    await tester.tap(find.text('الجزء ٥'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(repo.claims['circle-1']!.containsKey(5), isTrue);
    expect(repo.claims['circle-1']![5]!.ownerName, 'محمد');
  });

  testWidgets('لما الحجز يفشل مفيش رسالة نجاح', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    await repo.createCircle(name: 'ختمة', displayName: 'محمد');
    final CirclesController controller = CirclesController(repository: repo);
    await controller.init();
    addTearDown(controller.dispose);

    await pumpCircleScreen(tester, controller);

    repo.claims['circle-1']![6] = const JuzSlot(
      number: 6,
      state: JuzState.reading,
      ownerUid: 'uid-other',
      ownerName: 'أحمد',
    );
    final bool ok = await controller.claim(6);
    await tester.pump();

    expect(ok, isFalse);
    expect(controller.errorMessage, contains('اتحجز'));
    expect(repo.claims['circle-1']![6]!.ownerName, 'أحمد');
  });

  testWidgets('اللي جاي من الكاش بيبان «بنحدّث»، مش «مفيش اتصال»', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    final CirclesController controller = await pumpCircles(tester, repo);
    addTearDown(controller.dispose);
    final Circle? created = await controller.createCircle('ختمة');
    repo.circleSnapshots = <CircleSnapshot>[
      repo.snapshotOf(created!.id, fromCache: true),
    ];

    await controller.openCircle(created.id);
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text('بنحدّث الختمات'), findsOneWidget);
    expect(find.text('مفيش اتصال بالإنترنت'), findsNothing);

    // قفل الختمة بيوقف مؤقت الانتظار، فمفيش حاجة معلّقة بعد الاختبار.
    controller.closeCircle();
    await tester.pump();
  });
}
