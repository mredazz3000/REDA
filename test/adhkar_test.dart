import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/adhkar/adhkar_data.dart';
import 'package:reda/features/adhkar/adhkar_quran.dart';
import 'package:reda/features/adhkar/adhkar_screen.dart';
import 'package:reda/features/adhkar/adhkar_store.dart';
import 'package:reda/quran/quran_models.dart';
import 'package:reda/quran/quran_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// بيقرأ ملف القرآن المدمج كنص خام، من غير أي وسيط، عشان الاختبار ما يعتمدش
/// على نفس الكود اللي بيبني الذكر.
Map<String, String> rawAyahsByKey() {
  final String raw = File('assets/quran/quran-uthmani.txt').readAsStringSync();
  final Map<String, String> byKey = <String, String>{};
  for (final String line in const LineSplitter().convert(raw)) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final int firstBar = line.indexOf('|');
    if (firstBar <= 0) continue;
    final int secondBar = line.indexOf('|', firstBar + 1);
    if (secondBar < 0) continue;
    byKey['${line.substring(0, firstBar)}:${line.substring(firstBar + 1, secondBar)}'] =
        line.substring(secondBar + 1);
  }
  return byKey;
}

Future<void> pumpAdhkar(
  WidgetTester tester,
  AdhkarStore store, {
  required QuranRepository quran,
  Size size = const Size(1080, 2400),
  double pixelRatio = 3,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AdhkarScreen(store: store, quran: quran),
    ),
  );
  // أول إطار، وبعده تحميل نص القرآن من الأصول.
  await tester.pump();
  await tester.pumpAndSettle();
}

/// بيدوّر على نص العدّاد جوه بطاقة ذكر معيّن ويرجّعه.
Text counterOf(WidgetTester tester, String id) {
  final Finder finder = find.descendant(
    of: find.byKey(ValueKey<String>(id)),
    matching: find.byWidgetPredicate(
      (Widget widget) => widget is Text && (widget.data ?? '').contains('/'),
    ),
  );
  expect(finder, findsOneWidget, reason: '$id: مفيش عدّاد في البطاقة');
  return tester.widget<Text>(finder);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepository repository;

  setUpAll(() async {
    repository = await QuranRepository.load();
  });

  group('الآيات في أذكار الصباح والمساء', () {
    test('آية الكرسي والمعوذات في أول الصباح والمساء، بترتيب حصن المسلم', () {
      final List<AdhkarCategory> categories = adhkarWithQuran(repository);
      for (final String id in <String>['morning', 'evening']) {
        final AdhkarCategory category =
            categories.firstWhere((AdhkarCategory c) => c.id == id);
        final List<Dhikr> quran =
            category.items.where((Dhikr dhikr) => dhikr.isQuran).toList();

        expect(
          quran.map((Dhikr dhikr) => dhikr.passage!.surah).toList(),
          <int>[2, 112, 113, 114],
          reason: '$id: الترتيب لازم يكون آية الكرسي وبعدها الإخلاص فالفلق فالناس',
        );
        // الآيات بتيجي في أول المجموعة، زي باب حصن المسلم.
        expect(category.items.first.isQuran, isTrue, reason: '$id: الآيات مش في الأول');

        // آية الكرسي مرة واحدة، والمعوذات تلات مرات لكل سورة.
        expect(quran.first.target, 1);
        expect(quran.skip(1).map((Dhikr dhikr) => dhikr.target).toList(), <int>[3, 3, 3]);
        expect(quran.first.passage!.fromAyah, 255);
        expect(quran.first.passage!.toAyah, 255);
      }
    });

    test('خاتمة البقرة (٢٨٥-٢٨٦) في أذكار النوم زي ما حصن المسلم بيحطها', () {
      final AdhkarCategory sleep = adhkarWithQuran(repository)
          .firstWhere((AdhkarCategory c) => c.id == 'sleep');
      final List<Dhikr> quran =
          sleep.items.where((Dhikr dhikr) => dhikr.isQuran).toList();
      expect(quran.length, 1);
      expect(quran.single.passage!.surah, 2);
      expect(quran.single.passage!.fromAyah, 285);
      expect(quran.single.passage!.toAyah, 286);
      expect(quran.single.target, 1);
      expect(quran.single.reference, 'سورة البقرة، الآيتان ٢٨٥-٢٨٦');
      expect(quran.single.note, contains('كفتاه'));
    });

    test('كل ذكر قرآني معاه مرجعه وسورته، والمجموعات التانية ما اتغيّرتش', () {
      final List<AdhkarCategory> categories = adhkarWithQuran(repository);
      expect(categories.length, kAdhkar.length);
      for (final Dhikr dhikr in quranAdhkarOf(repository)) {
        expect(dhikr.isQuran, isTrue);
        expect(dhikr.reference, isNotNull);
        expect(dhikr.reference, contains('سورة'));
        expect(
          dhikr.reference,
          anyOf(contains('الآية'), contains('الآيتان'), contains('الآيات')),
        );
        expect(dhikr.text.trim(), isNotEmpty);
        expect(dhikr.target, greaterThan(0));
      }
      // «بعد الصلاة» ملهاش آيات، فبتفضل زي ما هي.
      final AdhkarCategory prayer = categories
          .firstWhere((AdhkarCategory c) => c.id == 'after_prayer');
      expect(prayer.items.any((Dhikr dhikr) => dhikr.isQuran), isFalse);
      expect(prayer.items.length, kAdhkar.last.items.length);
    });

    test('«حسبي الله لا إله إلا هو» مرة واحدة زي حصن المسلم', () {
      final List<Dhikr> hisbAllah = <Dhikr>[
        for (final AdhkarCategory category in adhkarWithQuran(repository))
          ...category.items.where((Dhikr d) => d.text.contains('حسبي الله')),
      ];
      expect(hisbAllah.length, 2, reason: 'لازم تكون في الصباح والمساء');
      for (final Dhikr dhikr in hisbAllah) {
        expect(dhikr.target, 1, reason: '${dhikr.id}: حصن المسلم بيقول مرة واحدة');
      }
    });

    test('مفيش id متكرر بعد إضافة الآيات', () {
      final Set<String> ids = <String>{};
      for (final AdhkarCategory category in adhkarWithQuran(repository)) {
        for (final Dhikr dhikr in category.items) {
          expect(ids.add(dhikr.id), isTrue, reason: 'الـid ${dhikr.id} متكرر');
        }
      }
    });
  });

  group('النص بيتقرأ من ملف القرآن، مش مكتوب بالإيد', () {
    test('كل آية في الأذكار موجودة حرفيًا في quran-uthmani.txt', () {
      final String raw = File('assets/quran/quran-uthmani.txt').readAsStringSync();
      final Map<String, String> rawAyahs = rawAyahsByKey();
      final List<Dhikr> quran = quranAdhkarOf(repository);
      expect(quran.length, greaterThanOrEqualTo(9));

      for (final Dhikr dhikr in quran) {
        final QuranPassage passage = dhikr.passage!;
        for (int number = passage.fromAyah; number <= passage.toAyah; number++) {
          final String ayah = rawAyahs['${passage.surah}:$number']!;
          expect(ayah.trim(), isNotEmpty);
          expect(
            raw.contains(ayah),
            isTrue,
            reason: 'الآية ${passage.surah}:$number مش موجودة حرفيًا في الملف',
          );
          expect(
            dhikr.text.contains(ayah),
            isTrue,
            reason: '${dhikr.id}: الآية ${passage.surah}:$number ناقصة من نص الذكر',
          );
        }
      }
    });

    test('نص كل ذكر هو نفسه سطور الملف للآيات المطلوبة، آية آية', () {
      final Map<String, String> rawAyahs = rawAyahsByKey();
      for (final Dhikr dhikr in quranAdhkarOf(repository)) {
        final QuranPassage passage = dhikr.passage!;
        final List<String> expected = <String>[
          for (int number = passage.fromAyah; number <= passage.toAyah; number++)
            rawAyahs['${passage.surah}:$number']!,
        ];
        expect(
          dhikr.text,
          expected.join(' '),
          reason: '${dhikr.id}: النص مش مطابق للملف حرفيًا',
        );
      }
    });

    test('كل مقطع قرآني جوه حدود سورته في quran-meta.json', () {
      for (final AdhkarCategory category in adhkarWithQuran(repository)) {
        for (final Dhikr dhikr in category.items.where((Dhikr d) => d.isQuran)) {
          final QuranPassage passage = dhikr.passage!;
          final SurahInfo info = repository.meta.surah(passage.surah);
          expect(passage.fromAyah, greaterThanOrEqualTo(1));
          expect(passage.toAyah, lessThanOrEqualTo(info.ayahCount),
              reason: '${dhikr.id}: آية خارج السورة');
          expect(passage.fromAyah, lessThanOrEqualTo(passage.toAyah));
        }
      }
    });
  });

  group('عدّاد الأذكار مع الذكر اللي بيتكرر ٣ مرات', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      AdhkarStore.resetForTest();
    });

    test('العدّاد بيقف عند ٣ وبيسجّل الذكر خلص', () async {
      final AdhkarStore store = await AdhkarStore.instance();
      final AdhkarCategory morning = adhkarWithQuran(repository)
          .firstWhere((AdhkarCategory c) => c.id == 'morning');
      final Dhikr ikhlas =
          morning.items.firstWhere((Dhikr d) => d.id == 'morning_quran_ikhlas');

      for (int i = 0; i < 5; i++) {
        await store.increment(ikhlas);
      }
      expect(store.countOf(ikhlas.id), 3);
      expect(store.isDone(ikhlas), isTrue);
      expect(store.doneCount(morning), 1);
    });

    test('عدّاد الذكر اللي مرة واحدة بيسجّل من أول ضغطة', () async {
      final AdhkarStore store = await AdhkarStore.instance();
      final AdhkarCategory morning = adhkarWithQuran(repository)
          .firstWhere((AdhkarCategory c) => c.id == 'morning');
      final Dhikr kursi =
          morning.items.firstWhere((Dhikr d) => d.id == 'morning_quran_kursi');
      await store.increment(kursi);
      await store.increment(kursi);
      expect(store.countOf(kursi.id), 1);
      expect(store.isDone(kursi), isTrue);
    });

    test('العدّاد بيتحفظ على الجهاز وبيرجع تاني في نفس اليوم', () async {
      final AdhkarStore store = await AdhkarStore.instance();
      final Dhikr falaq = quranAdhkarOf(repository)
          .firstWhere((Dhikr d) => d.id == 'morning_quran_falaq');
      await store.increment(falaq);
      await store.increment(falaq);

      AdhkarStore.resetForTest();
      final AdhkarStore reopened = await AdhkarStore.instance();
      expect(reopened.countOf(falaq.id), 2);
      expect(reopened.isDone(falaq), isFalse);
    });

    test('عدّاد يوم فات بيتصفّر مع اليوم الجديد', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'adhkar.state': jsonEncode(<String, Object>{
          'day': '2020-01-01',
          'counts': <String, int>{'morning_quran_ikhlas': 3},
        }),
      });
      AdhkarStore.resetForTest();
      final AdhkarStore store = await AdhkarStore.instance();
      expect(store.countOf('morning_quran_ikhlas'), 0);
    });
  });

  group('شاشة الأذكار', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      AdhkarStore.resetForTest();
    });

    testWidgets('بتعرض الآيات بشارة قرآن ومرجعها وعددها', (WidgetTester tester) async {
      final AdhkarStore store = await AdhkarStore.instance();
      await pumpAdhkar(tester, store, quran: repository);

      final Dhikr kursi = quranAdhkarOf(repository)
          .firstWhere((Dhikr d) => d.id == 'morning_quran_kursi');

      expect(find.text('قرآن'), findsWidgets);
      expect(find.text('سورة البقرة، الآية ٢٥٥'), findsOneWidget);
      expect(find.text(kursi.text), findsOneWidget);
      // عدّاد الذكر اللي مرة واحدة: ٠ / ١
      final Text kursiCounter = counterOf(tester, 'morning_quran_kursi');
      expect(kursiCounter.data, '٠/١');
      expect(kursiCounter.textDirection, TextDirection.ltr);
      // الآيات بقت جزء من عدد المجموعة: ٨ أذكار + ٤ آيات.
      expect(find.text('٠/١٢'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('الضغط على ذكر بيتكرر ٣ مرات بيمشي ١ ٢ ٣ وبعدها بيقف', (
      WidgetTester tester,
    ) async {
      final AdhkarStore store = await AdhkarStore.instance();
      await pumpAdhkar(tester, store, quran: repository);

      expect(find.text('٠/١٢'), findsOneWidget);

      // آية الكرسي طويلة، فبطاقة الإخلاص محتاجة تمرير لحد ما تبان.
      final Finder card = find.byKey(const ValueKey<String>('morning_quran_ikhlas'));
      await tester.scrollUntilVisible(
        card,
        300,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey<String>('adhkar_list')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(card, findsOneWidget);

      // الذكر اللي بيتكرر ٣ مرات: العدّاد لازم يتقري «٠/٣» من الشمال
      // لليمين، مش «٣/٠» زي ما بيحصل لو ساب الأرقام لاتجاه السطر العربي.
      final Text before = counterOf(tester, 'morning_quran_ikhlas');
      expect(before.data, '٠/٣');
      expect(before.textDirection, TextDirection.ltr);

      // ضغطة واحدة: ١/٣. وبنتأكد إن «١» مرسوم على شمال «٣» فعلًا، مش
      // بس إن النص الداخلي صح.
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pump();
      final Text oneOfThree = counterOf(tester, 'morning_quran_ikhlas');
      expect(oneOfThree.data, '١/٣');
      final RenderParagraph paragraph =
          tester.renderObject<RenderParagraph>(find.text('١/٣'));
      final String plain = paragraph.text.toPlainText();
      final double firstX =
          paragraph.getOffsetForCaret(const TextPosition(offset: 0), Rect.zero).dx;
      final double lastX = paragraph
          .getOffsetForCaret(TextPosition(offset: plain.length - 1), Rect.zero)
          .dx;
      expect(firstX, lessThan(lastX), reason: 'العدّاد بيتقري بالعكس');

      for (int i = 0; i < 3; i++) {
        await tester.ensureVisible(card);
        await tester.tap(card);
        await tester.pump();
      }

      final Text after = counterOf(tester, 'morning_quran_ikhlas');
      expect(after.data, '٣/٣');
      expect(after.textDirection, TextDirection.ltr);
      expect(find.text('خلصت'), findsWidgets);
      expect(store.countOf('morning_quran_ikhlas'), 3);
      expect(find.text('١/١٢'), findsOneWidget);
      expect(store.doneCount(adhkarWithQuran(repository).first), 1);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('آية الكرسي الطويلة بتلف على أسطر من غير ما تتقطع على شاشة ضيقة', (
      WidgetTester tester,
    ) async {
      final AdhkarStore store = await AdhkarStore.instance();
      // شاشة ضيقة: ٣٦٠ نقطة عرض.
      await pumpAdhkar(
        tester,
        store,
        quran: repository,
        size: const Size(720, 1280),
        pixelRatio: 2,
      );

      final Dhikr kursi = quranAdhkarOf(repository)
          .firstWhere((Dhikr d) => d.id == 'morning_quran_kursi');
      final Finder verse = find.text(kursi.text);
      expect(verse, findsOneWidget);
      // النص كامل في الودجت، وارتفاعه أكبر من سطر واحد يعني بيلف.
      expect(tester.getSize(verse).height, greaterThan(120));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
