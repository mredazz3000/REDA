import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/cards/card_export.dart';
import 'package:reda/features/cards/card_models.dart';
import 'package:reda/features/cards/card_painter.dart';
import 'package:reda/features/cards/cards_screen.dart';

import 'test_helpers.dart';

/// بيفتح شاشة لوحدها بنفس الثيم والاتجاه بتاع التطبيق.
Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1080, 5400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: screen,
    ),
  );
  await tester.pump(const Duration(milliseconds: 120));
}

/// بيستنى لحد ما [condition] يتحقق، بدل ما نستنى وقت ثابت.
///
/// رسم الكارت بيستخدم محرك الرسومات ووقت حقيقي، ووقت الرسم بيطول لما الجهاز
/// يبقى مشغول (زي ما بيحصل في CI وسط باقي الاختبارات). الانتظار الثابت ٣٠٠
/// مللي كان بيخلّي الاختبار يفشل على السيرفر ويمرّ محليًا.
Future<void> waitUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final DateTime deadline = DateTime.now().add(timeout);
  while (!condition() && DateTime.now().isBefore(deadline)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump();
  }
}

/// بتسجّل الصورة اللي وصلت بدل ما تفتح شيت مشاركة حقيقي.
class RecordingSharer implements CardSharer {
  Uint8List? bytes;
  String? fileName;
  int calls = 0;

  @override
  Future<void> shareImage(Uint8List bytes, {required String fileName, String? text}) async {
    this.bytes = bytes;
    this.fileName = fileName;
    calls++;
  }
}

bool looksLikePng(Uint8List bytes) =>
    bytes.length > 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;

CardContent contentFor({
  CardTemplate template = CardTemplate.medallion,
  String message = 'كل سنة وانت طيب',
  String sender = 'محمد',
}) {
  return CardContent(
    occasion: kCardOccasions.first,
    template: template,
    message: message,
    sender: sender,
  );
}

void main() {
  group('بيانات الكروت', () {
    test('المناسبات كلها ليها عنوان ومفتاح مش متكرر', () {
      expect(kCardOccasions, isNotEmpty);
      final Set<String> keys =
          kCardOccasions.map((CardOccasion occasion) => occasion.key).toSet();
      expect(keys.length, kCardOccasions.length);
      for (final CardOccasion occasion in kCardOccasions) {
        expect(occasion.title.trim(), isNotEmpty);
      }
    });

    test('أسماء المناسبات الإسلامية منقولة من بيانات التقويم', () {
      // الأسماء دي موجودة حرفيًا في lib/features/hijri/islamic_occasions.dart.
      const List<String> fromCalendar = <String>[
        'عيد الفطر',
        'عيد الأضحى',
        'أول رمضان',
        'يوم عرفة',
        'بداية السنة الهجرية',
      ];
      final Set<String> titles =
          kCardOccasions.map((CardOccasion occasion) => occasion.title).toSet();
      for (final String title in fromCalendar) {
        expect(titles, contains(title));
      }
    });
  });

  group('تصدير الصورة', () {
    testWidgets('بيطلع صورة PNG بالمقاس المطلوب', (WidgetTester tester) async {
      final Uint8List? bytes = await tester.runAsync(
        () => renderCardPng(contentFor()),
      );
      expect(bytes, isNotNull);
      expect(looksLikePng(bytes!), isTrue);

      final ui.Image image = await tester.runAsync(() async {
        final ui.Codec codec = await ui.instantiateImageCodec(bytes);
        final ui.FrameInfo frame = await codec.getNextFrame();
        return frame.image;
      }) as ui.Image;
      expect(image.width, kCardExportWidth);
      expect(image.height, kCardExportHeight);
      image.dispose();
    });

    testWidgets('التصميمات التلاتة بتترسم كلها', (WidgetTester tester) async {
      for (final CardTemplate template in CardTemplate.values) {
        final Uint8List? bytes = await tester.runAsync(
          () => renderCardPng(contentFor(template: template)),
        );
        expect(looksLikePng(bytes!), isTrue, reason: 'قالب ${template.name}');
        expect(bytes.length, greaterThan(1000));
      }
    });

    testWidgets('الكارت الفاضي (بدون رسالة) بيترسم برضه', (WidgetTester tester) async {
      final Uint8List? bytes = await tester.runAsync(
        () => renderCardPng(contentFor(message: '', sender: '')),
      );
      expect(looksLikePng(bytes!), isTrue);
    });
  });

  group('شاشة الكروت', () {
    testWidgets('بتفتح بمعاينة ومناسبات وتصميمات', (WidgetTester tester) async {
      await pumpScreen(tester, CardsScreen(sharer: RecordingSharer()));

      expect(find.byKey(const ValueKey<String>('card-preview')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('card-occasion-eid-fitr')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('card-template-medallion')), findsOneWidget);
      expect(find.textContaining('التصميم مرسوم بالكود'), findsOneWidget);
    });

    testWidgets('اختيار مناسبة وتصميم وكتابة رسالة، والمشاركة بتبعت صورة PNG', (
      WidgetTester tester,
    ) async {
      final RecordingSharer sharer = RecordingSharer();
      await pumpScreen(tester, CardsScreen(sharer: sharer));

      await tester.tap(find.byKey(const ValueKey<String>('card-occasion-ramadan')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('card-template-arches')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey<String>('card-message')),
        'رمضان كريم عليكم',
      );
      await tester.pump();

      // رسم الصورة بيستخدم محرك الرسومات، فلازم وقت حقيقي مش وقت وهمي.
      await tester.tap(find.byKey(const ValueKey<String>('card-share')));
      await tester.pump();
      await waitUntil(tester, () => sharer.calls > 0);
      await tester.pumpAndSettle();

      expect(sharer.calls, 1);
      expect(looksLikePng(sharer.bytes!), isTrue);
      expect(sharer.fileName, 'reda-card-ramadan.png');
    });

    testWidgets('المعاينة بتتغيّر لما تختار قالب تاني', (WidgetTester tester) async {
      await pumpScreen(tester, CardsScreen(sharer: RecordingSharer()));
      GreetingCardPainter painterNow() =>
          tester.widget<CustomPaint>(find.byKey(const ValueKey<String>('card-preview')))
              .painter! as GreetingCardPainter;

      expect(painterNow().content.template, CardTemplate.medallion);
      await tester.tap(find.byKey(const ValueKey<String>('card-template-lattice')));
      await tester.pump();
      expect(painterNow().content.template, CardTemplate.lattice);
    });
  });

  group('الربط في تبويب المزيد', () {
    testWidgets('أداة «كروت التهنئة» بتفتح الشاشة الحقيقية', (WidgetTester tester) async {
      await pumpReda(tester);
      await tapTab(tester, 'المزيد');
      final Finder tile = find.text('كروت التهنئة');
      await tester.ensureVisible(tile.first);
      await tester.pump();
      await tester.tap(tile.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(CardsScreen), findsOneWidget);

      await disposeReda(tester);
    });
  });
}
