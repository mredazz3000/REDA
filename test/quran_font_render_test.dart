import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/quran/quran_theme.dart';

/// اختبار بصري لخط المصحف: بيرسم صفحات فيها تشكيل كثيف وعلامات وقف،
/// وبيطلّع صور PNG عشان تتراجع بالعين، مش بس الكود يترجم.
///
/// مكان حفظ الصور: بنمرّره بـ --dart-define=RENDERS_DIR=...
/// والافتراضي مجلد مؤقت، عشان الاختبار يشتغل في أي بيئة من غير ما يحتاج جذر الجهاز.
const String _outDir = String.fromEnvironment('RENDERS_DIR', defaultValue: '');

String get _outputDir {
  if (_outDir.isNotEmpty) return _outDir;
  return '${Directory.systemTemp.path}/reda_quran_renders';
}

Future<void> _loadFont(String family, String path) async {
  final FontLoader loader = FontLoader(family);
  loader.addFont(Future<ByteData>.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

/// يقرأ نص آية من ملف المصحف اللي جوّه التطبيق، مش من نص مكتوب في الاختبار.
String _ayahText(int surah, int ayah) {
  final List<String> lines = File('assets/quran/quran-uthmani.txt').readAsLinesSync();
  for (final String line in lines) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final List<String> parts = line.split('|');
    if (parts.length < 3) continue;
    if (int.tryParse(parts[0]) == surah && int.tryParse(parts[1]) == ayah) return parts[2];
  }
  throw StateError('الآية $surah:$ayah مش موجودة');
}

Widget _page({
  required List<({String text, int number})> ayahs,
  required double fontSize,
  String? fontFamily,
  bool justify = true,
  int? highlightNumber,
  Color background = kQuranBg,
}) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Container(
      color: background,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final ({String text, int number}) ayah in ayahs)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text.rich(
                TextSpan(
                  children: quranAyahSpans(
                    text: ayah.text,
                    ayahNumber: ayah.number,
                    fontSize: fontSize,
                    isReciting: highlightNumber == ayah.number,
                  ).map((InlineSpan span) {
                    // لو مطلوب خط تاني (قبل/بعد)، بنستبدل العائلة بس.
                    if (fontFamily == null || span is! TextSpan || span.style == null) {
                      return span;
                    }
                    return TextSpan(
                      text: span.text,
                      style: span.style!.copyWith(fontFamily: fontFamily),
                    );
                  }).toList(),
                ),
                textDirection: TextDirection.rtl,
                textAlign: justify ? TextAlign.justify : TextAlign.start,
                style: quranTextStyle(fontSize: fontSize),
              ),
            ),
        ],
      ),
    ),
  );
}

Future<void> _capture(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    final File file = File('$_outputDir/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> _pumpShot(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 2200);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      debugShowCheckedModeBanner: false,
      home: Material(
        color: kQuranBg,
        child: RepaintBoundary(key: const Key('shot'), child: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFont('AmiriQuran', 'assets/fonts/AmiriQuran.ttf');
    await _loadFont('Tajawal', 'assets/fonts/Tajawal-Regular.ttf');
    Directory(_outputDir).createSync(recursive: true);
    // ignore: avoid_print
    print('renders: $_outputDir');
  });

  testWidgets('آية الكرسي بتترسم بخط المصحف من غير قطع', (WidgetTester tester) async {
    final List<({String text, int number})> ayahs = <({String text, int number})>[
      (text: _ayahText(2, 255), number: 255),
      (text: _ayahText(2, 256), number: 256),
      (text: _ayahText(2, 257), number: 257),
    ];
    await _pumpShot(tester, _page(ayahs: ayahs, fontSize: 24));
    await _capture(tester, '01_baqarah_255_257_amiri_24');
    expect(find.byType(RichText), findsWidgets);
  });

  testWidgets('أكبر حجم خط: العلامات مش بتتقص', (WidgetTester tester) async {
    final List<({String text, int number})> ayahs = <({String text, int number})>[
      (text: _ayahText(2, 255), number: 255),
      (text: _ayahText(2, 286), number: 286),
    ];
    await _pumpShot(tester, _page(ayahs: ayahs, fontSize: 34));
    await _capture(tester, '02_max_size_34');
    expect(find.byType(RichText), findsWidgets);
  });

  testWidgets('علامات الوقف والسجدة موجودة في الخط', (WidgetTester tester) async {
    // نص بيجمع علامات الوقف (ۖ ۗ ۘ ۙ ۚ ۛ ۜ) وعلامة السجدة (۩) والحزب (۞)،
    // عشان نتأكد إن الخط بيرسمها كلها مش بيرمي مربعات.
    const String marks = '۩ ۞ ۖ ۗ ۘ ۙ ۚ ۛ ۜ ۟ ۠ ۡ ۢ ۣ ۤ ۥ ۦ ۧ ۨ ۪ ۫ ۬ ۭ';
    const String sample = 'وَمِنَ ٱلنَّاسِ مَن يَقُولُ ءَامَنَّا ۖ بِٱللَّهِ ۘ وَمَا هُم بِمُؤْمِنِينَ ۩';
    await _pumpShot(
      tester,
      _page(
        ayahs: <({String text, int number})>[
          (text: sample, number: 8),
          (text: marks, number: 9),
        ],
        fontSize: 26,
      ),
    );
    await _capture(tester, '03_waqf_sajdah_marks');
    expect(find.byType(RichText), findsWidgets);
  });

  testWidgets('التظليل بيتحاذى مع الحروف', (WidgetTester tester) async {
    final List<({String text, int number})> ayahs = <({String text, int number})>[
      (text: _ayahText(2, 255), number: 255),
      (text: _ayahText(2, 256), number: 256),
    ];
    await _pumpShot(
      tester,
      _page(ayahs: ayahs, fontSize: 26, highlightNumber: 255),
    );
    await _capture(tester, '04_highlight_ayah');
    expect(find.byType(RichText), findsWidgets);
  });

  testWidgets('نفس الآية بخط الواجهة القديم للمقارنة', (WidgetTester tester) async {
    final List<({String text, int number})> ayahs = <({String text, int number})>[
      (text: _ayahText(2, 255), number: 255),
      (text: _ayahText(2, 256), number: 256),
    ];
    await _pumpShot(
      tester,
      _page(ayahs: ayahs, fontSize: 24, fontFamily: 'Tajawal'),
    );
    await _capture(tester, '05_same_ayah_tajawal_before');
    expect(find.byType(RichText), findsWidgets);
  });
}
