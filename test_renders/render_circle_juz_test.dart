/// بترسم شاشات خاتمة كصور، عشان الشكل يتشاف بعين قبل ما أي حد يقول إنه خلص.
///
/// الملف ده مش جوه `test/` عشان `flutter test` العادي ما يقارنش صور؛ الـworkflow
/// بيشغّله بـ`--update-goldens` وبيرفع الصور كـartifact.
library;

import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/circles/circle_juz_screen.dart';
import 'package:reda/features/circles/circle_models.dart';
import 'package:reda/features/circles/circle_screen.dart';
import 'package:reda/features/circles/circles_controller.dart';
import 'package:reda/features/circles/juz_done_card.dart';
import 'package:reda/quran/quran_models.dart';
import 'package:reda/quran/quran_reader_screen.dart';
import 'package:reda/quran/quran_repository.dart';
import 'package:reda/quran/quran_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/circles_test_support.dart';

const double kPhoneWidth = 390;
const double kPhoneHeight = 844;

Future<void> _loadFont(String family, List<String> assets) async {
  final FontLoader loader = FontLoader(family);
  for (final String asset in assets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}

Widget _app(Widget child) => MaterialApp(
      theme: buildRedaTheme(),
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFont('Tajawal', <String>[
      'assets/fonts/Tajawal-Regular.ttf',
      'assets/fonts/Tajawal-Medium.ttf',
      'assets/fonts/Tajawal-Bold.ttf',
      'assets/fonts/Tajawal-ExtraBold.ttf',
    ]);
    await _loadFont('AmiriQuran', <String>['assets/fonts/AmiriQuran.ttf']);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('صور شاشة الختمة وآخر الجزء', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(kPhoneWidth * 3, kPhoneHeight * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final QuranRepository repository = await QuranRepository.load();
    final QuranStore store = await QuranStore.instance();

    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    await repo.createCircle(name: 'ختمة رمضان', displayName: 'محمد');
    repo.claims['circle-1']![3] = const JuzSlot(
      number: 3,
      state: JuzState.reading,
      ownerUid: 'uid-me',
      ownerName: 'محمد',
    );
    repo.claims['circle-1']![4] = const JuzSlot(
      number: 4,
      state: JuzState.reading,
      ownerUid: 'uid-other',
      ownerName: 'أحمد',
    );
    repo.claims['circle-1']![5] = const JuzSlot(
      number: 5,
      state: JuzState.done,
      ownerUid: 'uid-me',
      ownerName: 'محمد',
    );

    final CirclesController controller = CirclesController(repository: repo);
    await controller.init();
    addTearDown(controller.dispose);
    await controller.openCircle('circle-1');

    // ١) شبكة الأجزاء زي ما بتبان في الختمة.
    final GlobalKey gridKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: gridKey,
        child: _app(CircleScreen(controller: controller, circleId: 'circle-1')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await expectLater(find.byKey(gridKey), matchesGoldenFile('renders/circle_grid.png'));

    // ٢) آخر الجزء: قارئ حقيقي بآيتين من الجزء ٣٠، وتحته زر «تم».
    final List<Ayah> tail = repository.ayahsOfJuz(30).take(2).toList();
    final GlobalKey endKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: endKey,
        child: _app(
          QuranReaderScreen(
            repository: repository,
            store: store,
            ayahs: tail,
            title: 'الجزء ٣٠',
            footer: JuzDoneCard(number: 30, done: false, saving: false, onFinish: () {}),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await expectLater(find.byKey(endKey), matchesGoldenFile('renders/juz_end.png'));

    // ٣) نفس المكان بعد ما الجزء يتسجّل.
    final GlobalKey doneKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: doneKey,
        child: _app(
          QuranReaderScreen(
            repository: repository,
            store: store,
            ayahs: tail,
            title: 'الجزء ٣٠',
            footer: JuzDoneCard(number: 30, done: true, saving: false, onFinish: () {}),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await expectLater(find.byKey(doneKey), matchesGoldenFile('renders/juz_done.png'));

    // ٤) شاشة الجزء اللي بتتفتح من الختمة.
    final GlobalKey openKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: openKey,
        child: _app(
          CircleJuzScreen(
            controller: controller,
            slot: controller.circle!.juz(3),
            repository: repository,
            store: store,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await expectLater(find.byKey(openKey), matchesGoldenFile('renders/juz_open.png'));

    // القارئ بيأجّل حفظ آخر موضع ٧٠٠ مللي، فنسيبه يخلص قبل ما الاختبار يقفل.
    await tester.pump(const Duration(seconds: 1));
  });
}
