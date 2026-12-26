/// الجزء في ختمة: الدوسة التانية بتفتح الجزء، وآخر صفحته «تم» بتسجّله في
/// نفس عدّاد الختمة.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/circles/circle_juz_screen.dart';
import 'package:reda/features/circles/circle_models.dart';
import 'package:reda/features/circles/circle_screen.dart';
import 'package:reda/features/circles/circles_controller.dart';
import 'package:reda/quran/quran_repository.dart';
import 'package:reda/quran/quran_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'circles_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepository repository;
  late QuranStore store;

  setUpAll(() async {
    repository = await QuranRepository.load();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    store = await QuranStore.instance();
  });

  Future<CirclesController> pumpCircle(
    WidgetTester tester,
    FakeCirclesRepository repo,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final CirclesController controller = CirclesController(repository: repo);
    await controller.init();
    addTearDown(controller.dispose);
    await controller.openCircle('circle-1');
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
    return controller;
  }

  testWidgets('الجزء بتاعي: الدوسة التانية بتفتح الجزء نفسه', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    await repo.createCircle(name: 'ختمة', displayName: 'محمد');
    repo.claims['circle-1']![3] = const JuzSlot(
      number: 3,
      state: JuzState.reading,
      ownerUid: 'uid-me',
      ownerName: 'محمد',
    );
    await pumpCircle(tester, repo);

    await tester.tap(find.text('الجزء ٣'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CircleJuzScreen), findsOneWidget);
    // العنوان بيقول أي جزء، عشان مفيش لبس.
    expect(find.text('الجزء ٣'), findsWidgets);
  });

  testWidgets('الجزء بتاع حد تاني ما بيفتحش، وبيقول مع مين', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    await repo.createCircle(name: 'ختمة', displayName: 'محمد');
    repo.claims['circle-1']![4] = const JuzSlot(
      number: 4,
      state: JuzState.reading,
      ownerUid: 'uid-other',
      ownerName: 'أحمد',
    );
    await pumpCircle(tester, repo);

    await tester.tap(find.text('الجزء ٤'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CircleJuzScreen), findsNothing);
    expect(find.textContaining('مع أحمد'), findsOneWidget);
  });

  testWidgets('الضغطة الطويلة على جزء بتاعي بتفتح خيارات التسليم', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    await repo.createCircle(name: 'ختمة', displayName: 'محمد');
    repo.claims['circle-1']![7] = const JuzSlot(
      number: 7,
      state: JuzState.reading,
      ownerUid: 'uid-me',
      ownerName: 'محمد',
    );
    await pumpCircle(tester, repo);

    await tester.longPress(find.text('الجزء ٧'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('سيبه لحد تاني'), findsOneWidget);
    expect(find.text('خلّصت قراءة الجزء'), findsOneWidget);
  });

  testWidgets('زر «تم» في آخر الجزء بيسجّله مكتمل على السيرفر', (WidgetTester tester) async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    await repo.createCircle(name: 'ختمة', displayName: 'محمد');
    repo.claims['circle-1']![8] = const JuzSlot(
      number: 8,
      state: JuzState.reading,
      ownerUid: 'uid-me',
      ownerName: 'محمد',
    );
    final CirclesController controller = CirclesController(repository: repo);
    await controller.init();
    addTearDown(controller.dispose);
    await controller.openCircle('circle-1');

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildRedaTheme(),
        home: CircleJuzScreen(
          controller: controller,
          slot: controller.circle!.juz(8),
          repository: repository,
          store: store,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.scrollUntilVisible(
      find.text('تم — خلّصت الجزء ده'),
      600,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 200,
    );
    await tester.pump();

    await tester.tap(find.text('تم — خلّصت الجزء ده'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repo.claims['circle-1']![8]!.state, JuzState.done);
    expect(controller.circle!.completed, 1);

    // القارئ بيأجّل حفظ آخر موضع ٧٠٠ مللي، فنسيبه يخلص قبل ما الاختبار يقفل.
    await tester.pump(const Duration(seconds: 1));
  });
}
