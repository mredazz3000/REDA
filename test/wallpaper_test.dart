import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/wallpapers/wallpaper_painter.dart';
import 'package:reda/features/wallpapers/wallpaper_platform.dart';
import 'package:reda/features/wallpapers/wallpaper_renderer.dart';
import 'package:reda/features/wallpapers/wallpaper_screen.dart';
import 'package:reda/features/wallpapers/wallpaper_spec.dart';
import 'package:reda/features/wallpapers/wallpaper_text.dart';
import 'package:reda/quran/quran_models.dart';
import 'package:reda/quran/quran_repository.dart';

class FakeWallpaperPlatform implements WallpaperPlatform {
  FakeWallpaperPlatform({this.result = 'Pictures/REDA/test.png', this.error});

  String result;
  WallpaperException? error;
  int calls = 0;
  Uint8List? bytes;
  String? fileName;

  @override
  Future<String> savePng({required Uint8List bytes, required String fileName}) async {
    calls++;
    this.bytes = bytes;
    this.fileName = fileName;
    final WallpaperException? failure = error;
    if (failure != null) throw failure;
    return result;
  }
}

class FakeRenderer extends WallpaperRenderer {
  FakeRenderer({this.bytes});

  Uint8List? bytes;
  int calls = 0;

  @override
  Future<Uint8List> renderPng(
    WallpaperSpec spec, {
    WallpaperText? text,
    Size size = WallpaperRenderer.outputSize,
  }) async {
    calls++;
    return bytes ?? Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0]);
  }
}

Future<void> pumpScreen(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      builder: (BuildContext context, Widget? widget) => Directionality(
        textDirection: TextDirection.rtl,
        child: widget ?? const SizedBox.shrink(),
      ),
      home: child,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 60));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepository repository;
  late Map<int, WallpaperText> texts;

  setUpAll(() async {
    repository = await QuranRepository.load();
    texts = await WallpaperText.loadAll(kWallpaperSurahs);
  });

  group('الخلفيات', () {
    test('كل خلفية ليها هوية فريدة واسم وشرح', () {
      expect(kWallpapers.length, greaterThanOrEqualTo(6));
      final Set<String> ids = kWallpapers.map((WallpaperSpec s) => s.id).toSet();
      expect(ids.length, kWallpapers.length);
      for (final WallpaperSpec spec in kWallpapers) {
        expect(spec.title.trim(), isNotEmpty);
        expect(spec.caption.trim(), isNotEmpty);
      }
      expect(
        kWallpapers.where((WallpaperSpec s) => s.kind == WallpaperKind.geometric).length,
        greaterThanOrEqualTo(3),
      );
      expect(
        kWallpapers.where((WallpaperSpec s) => s.kind == WallpaperKind.calligraphic).length,
        greaterThanOrEqualTo(2),
      );
    });

    test('نص كل خلفية قرآنية هو السورة كاملة من الملف المدمج', () async {
      for (final WallpaperSpec spec in kWallpapers.where((WallpaperSpec s) => s.hasText)) {
        final int surah = spec.surah!;
        final List<Ayah> verses = repository.ayahsOfSurah(surah);
        final WallpaperText text = texts[surah]!;

        expect(text.ayahs, verses.map((Ayah ayah) => ayah.text).toList(),
            reason: 'نص السورة $surah لازم يطابق الملف حرف بحرف');
        expect(text.ayahs.length, verses.length);
        expect(text.surahName, repository.meta.surah(surah).name);
        expect(text.isComplete, isTrue);
      }
    });

    test('مفيش خلفية بتاخد جزء من آية: كل سطر آية كاملة من الملف', () async {
      for (final WallpaperSpec spec in kWallpapers.where((WallpaperSpec s) => s.hasText)) {
        final WallpaperText text = texts[spec.surah!]!;
        for (final String ayah in text.ayahs) {
          expect(ayah.trim(), isNotEmpty);
          expect(repository.ayahsOfSurah(spec.surah!).map((Ayah a) => a.text), contains(ayah));
        }
      }
    });

    test('كل خلفية بتترسم من غير أي استثناء، بأي مقاس', () {
      for (final WallpaperSpec spec in kWallpapers) {
        for (final Size size in const <Size>[Size(120, 260), Size(1080, 2340)]) {
          final ui.PictureRecorder recorder = ui.PictureRecorder();
          final Canvas canvas = Canvas(recorder, Offset.zero & size);
          WallpaperPainter(
            spec: spec,
            text: spec.surah == null ? null : texts[spec.surah!],
          ).paint(canvas, size);
          recorder.endRecording().dispose();
        }
      }
    });

    testWidgets('التحويل لصورة بيطلع PNG حقيقي بالمقاس المطلوب', (WidgetTester tester) async {
      await tester.runAsync(() async {
        final Uint8List bytes = await const WallpaperRenderer().renderPng(
          kWallpapers.first,
          size: const Size(180, 390),
        );
        expect(bytes.length, greaterThan(500));
        expect(bytes.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
      });
    });
  });

  group('شاشة الخلفيات', () {
    testWidgets('بتعرض كل الخلفيات كمعاينة حقيقية', (WidgetTester tester) async {
      await pumpScreen(
        tester,
        WallpaperScreen(platform: FakeWallpaperPlatform(), texts: texts),
      );

      expect(find.textContaining('مرسومة بالكود'), findsOneWidget);
      expect(find.text('خاتم'), findsOneWidget);
      expect(find.text('سورة الإخلاص'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('الضغط على خلفية بيفتح معاينة كاملة، والحفظ بيحفظ فعلاً', (
      WidgetTester tester,
    ) async {
      final FakeWallpaperPlatform platform = FakeWallpaperPlatform(result: 'Pictures/REDA/a.png');
      final FakeRenderer renderer = FakeRenderer();
      await pumpScreen(
        tester,
        WallpaperScreen(platform: platform, texts: texts, renderer: renderer),
      );

      await tester.tap(find.text('خاتم'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('حفظ في صور الموبايل'), findsOneWidget);

      await tester.tap(find.text('حفظ في صور الموبايل'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(renderer.calls, 1);
      expect(platform.calls, 1);
      expect(platform.bytes, isNotNull);
      expect(platform.fileName, contains('reda-khatam-'));
      expect(find.textContaining('اتحفظت في: Pictures/REDA/a.png'), findsOneWidget);
    });

    testWidgets('لما الحفظ يفشل، بتقول السبب الحقيقي مش «تم»', (WidgetTester tester) async {
      final FakeWallpaperPlatform platform = FakeWallpaperPlatform(
        error: const WallpaperException(
          'permission_denied',
          'التطبيق مش مسموح له يحفظ صور على الموبايل.',
        ),
      );
      await pumpScreen(
        tester,
        WallpaperPreviewScreen(
          spec: kWallpapers.first,
          platform: platform,
          renderer: FakeRenderer(),
        ),
      );

      await tester.tap(find.text('حفظ في صور الموبايل'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.textContaining('مش مسموح له يحفظ صور'), findsOneWidget);
      expect(find.textContaining('اتحفظت في'), findsNothing);
    });
  });
}
