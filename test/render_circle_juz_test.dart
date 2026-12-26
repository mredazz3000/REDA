/// بترسم شاشات خاتمة كصور، عشان الشكل يتشاف بعين قبل ما أي حد يقول إنه خلص.
///
/// الصور بتتكتب في `renders/` والـworkflow بيرفعها كـartifact.
library;

import 'dart:io';
import 'dart:typed_data' show ByteData;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show FontLoader, rootBundle;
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

const double kPhoneWidth = 390;
const double kPhoneHeight = 844;

Future<void> _loadFont(String family, List<String> assets) async {
  final FontLoader loader = FontLoader(family);
  for (final String asset in assets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}

Future<void> _save(WidgetTester tester, GlobalKey key, String name) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    final Directory dir = Directory('renders')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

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
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('صور شاشة الختمة وشاشة الجزء', (WidgetTester tester) async {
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

    final GlobalKey gridKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: gridKey,
        child: MaterialApp(
          theme: buildRedaTheme(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: CircleScreen(controller: controller, circleId: 'circle-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await _save(tester, gridKey, 'circle_grid');

    final GlobalKey juzKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: juzKey,
        child: MaterialApp(
          theme: buildRedaTheme(),
          home: CircleJuzScreen(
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
    await _save(tester, juzKey, 'juz_top');

    await tester.scrollUntilVisible(
      find.text('تم — خلّصت الجزء ده'),
      600,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 200,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await _save(tester, juzKey, 'juz_end');

    // الجزء اللي خلص خلاص: نفس الشاشة بتقول «متسجّل».
    await tester.pumpWidget(
      RepaintBoundary(
        key: juzKey,
        child: MaterialApp(
          theme: buildRedaTheme(),
          home: CircleJuzScreen(
            controller: controller,
            slot: controller.circle!.juz(5),
            repository: repository,
            store: store,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.scrollUntilVisible(
      find.text('الجزء ٥ خلص'),
      600,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 200,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await _save(tester, juzKey, 'juz_done');

    // القارئ بيأجّل حفظ آخر موضع ٧٠٠ مللي، فنسيبه يخلص قبل ما الاختبار يقفل.
    await tester.pump(const Duration(seconds: 1));
  });
}
