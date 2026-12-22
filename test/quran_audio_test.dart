import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reda/app/connection_guard.dart';
import 'package:reda/quran/quran_audio_api.dart';
import 'package:reda/quran/quran_audio_catalogue.dart';
import 'package:reda/quran/quran_audio_controller.dart';
import 'package:reda/quran/quran_audio_downloads.dart';
import 'package:reda/quran/quran_models.dart';
import 'package:reda/quran/quran_reader_screen.dart';
import 'package:reda/quran/quran_repository.dart';
import 'package:reda/quran/quran_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reda/quran/quran_timings.dart';

import 'test_helpers.dart';

/// آية اختبارية بنفس شكل نص التطبيق.
Ayah _ayah(int surah, int number, String text, int index) =>
    Ayah(surah: surah, number: number, text: text, index: index);

class FakeAudioOutput extends AudioOutput {
  String? source;
  bool playing = false;
  final List<Duration> seeks = <Duration>[];
  bool disposed = false;

  final StreamController<Duration> _position = StreamController<Duration>.broadcast();
  final StreamController<bool> _playing = StreamController<bool>.broadcast();
  final StreamController<void> _completed = StreamController<void>.broadcast();

  void emitPosition(Duration position) => _position.add(position);

  @override
  Future<void> setSource(String source) async => this.source = source;

  @override
  Future<void> play() async {
    playing = true;
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    playing = false;
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration position) async => seeks.add(position);

  @override
  Stream<Duration> get positionStream => _position.stream;

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  Stream<void> get completedStream => _completed.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    await _position.close();
    await _playing.close();
    await _completed.close();
  }
}

class FakeApi implements QuranAudioApi {
  FakeApi({
    this.timings,
    this.levels = const <TimingLevel>{TimingLevel.ayah},
    this.bytes = 1024,
  });

  SurahTimings? timings;
  Set<TimingLevel> levels;
  int bytes;
  int surahAudioCalls = 0;
  int timingsCalls = 0;
  Object? throwOnAudio;

  @override
  Future<SurahAudioInfo> surahAudio(QuranReciter reciter, int surah) async {
    surahAudioCalls++;
    if (throwOnAudio != null) throw throwOnAudio!;
    return SurahAudioInfo(
      url: 'https://example.test/${reciter.code}/$surah.mp3',
      levels: levels,
      bytes: bytes,
    );
  }

  @override
  Future<SurahTimings> surahTimings(
    QuranReciter reciter,
    int surah, {
    Set<TimingLevel> levels = const <TimingLevel>{TimingLevel.ayah},
  }) async {
    timingsCalls++;
    return timings ?? SurahTimings.none(surah, reciter.code);
  }

  @override
  void close() {}
}

SurahTimings _sampleTimings({bool withWords = false}) {
  final List<AyahTiming> ayahs = <AyahTiming>[
    const AyahTiming(ayah: 1, startMs: 0, endMs: 5000),
    const AyahTiming(ayah: 2, startMs: 5000, endMs: 11000),
    const AyahTiming(ayah: 3, startMs: 11500, endMs: 16000),
  ];
  final List<WordTiming> words = withWords
      ? <WordTiming>[
          const WordTiming(ayah: 1, word: 1, startMs: 0, endMs: 900),
          const WordTiming(ayah: 1, word: 2, startMs: 900, endMs: 1800),
          const WordTiming(ayah: 1, word: 3, startMs: 1800, endMs: 3000),
          const WordTiming(ayah: 2, word: 1, startMs: 5000, endMs: 6000),
          const WordTiming(ayah: 2, word: 2, startMs: 6000, endMs: 7000),
        ]
      : const <WordTiming>[];
  return SurahTimings(
    surah: 1,
    reciterCode: kDefaultReciter.code,
    level: withWords ? TimingLevel.word : TimingLevel.ayah,
    ayahs: ayahs,
    words: words,
    wordTexts: withWords
        ? <int, List<String>>{
            1: <String>['بسم', 'الله', 'الرحمن'],
            2: <String>['الحمد', 'لله'],
          }
        : const <int, List<String>>{},
  );
}

/// مصحف صغير للاختبارات: سورة واحدة بثلاث آيات.
QuranRepository _testRepository() {
  final List<Ayah> ayahs = <Ayah>[
    _ayah(1, 1, 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ', 0),
    _ayah(1, 2, 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ', 1),
    _ayah(1, 3, 'ٱلرَّحْمَٰنِ ٱلرَّحِيمِ', 2),
  ];
  final QuranMeta meta = QuranMeta(
    surahs: <SurahInfo>[
      const SurahInfo(
        number: 1,
        name: 'الفاتحة',
        transliteration: 'Al-Fatihah',
        englishName: 'The Opening',
        ayahCount: 3,
        revelationType: 'Meccan',
        firstAyahIndex: 0,
      ),
    ],
    juzs: const <JuzInfo>[],
    pages: const <PageInfo>[],
  );
  return QuranRepository(ayahs: ayahs, meta: meta);
}

void main() {
  group('كتالوج القرّاء', () {
    test('كل الأسماء اللي رضا طلبها موجودة في المجموعتين الصح', () {
      expect(kMurattalReciters.length, 19);
      expect(kMujawwadReciters.length, 5);

      final List<String> murattalNames =
          kMurattalReciters.map((QuranReciter r) => r.name).toList();
      for (final String name in <String>[
        'أبو بكر الشاطري',
        'محمود خليل الحصري',
        'أحمد بن علي العجمي',
        'عبدالله عواد الجهني',
        'سعود الشريم',
        'عبدالباسط عبدالصمد',
        'خالد الجليل',
        'محمد صديق المنشاوي',
        'ياسر الدوسري',
        'مشاري راشد العفاسي',
        'عبدالرحمن السديس',
        'ماهر المعيقلي',
        'سعد الغامدي',
        'محمد أيوب',
        'علي بن عبدالرحمن الحذيفي',
        'هاني الرفاعي',
        'محمود علي البنا',
        'إدريس أبكر',
        'علي جابر',
      ]) {
        expect(murattalNames, contains(name));
      }

      final List<String> mujawwadNames =
          kMujawwadReciters.map((QuranReciter r) => r.name).toList();
      expect(
        mujawwadNames,
        <String>['محمد صديق المنشاوي', 'محمود خليل الحصري', 'عبدالباسط عبدالصمد', 'محمود علي البنا', 'ماهر المعيقلي'],
      );

      // الخمسة اللي في المجموعتين بيظهروا في الاتنين فعلًا.
      for (final String shared in mujawwadNames) {
        expect(murattalNames, contains(shared));
      }
    });

    test('مفيش تلاوة مكرّرة، وكل تلاوة ليها رابط سورة صحيح', () {
      final List<QuranReciter> all = <QuranReciter>[
        ...kMurattalReciters,
        ...kMujawwadReciters,
      ];
      expect(all.map((QuranReciter r) => r.code).toSet().length, all.length);
      for (final QuranReciter reciter in all) {
        final String url = reciter.surahAudioUrl(2);
        expect(url, startsWith('https://'));
        expect(url, endsWith('/002.mp3'));
      }
    });

    test('تدوير على تلاوة بمعرّفها، والمعرّف الغلط بيرجع null', () {
      expect(reciterByCode('mahmoud-husary/r1')?.name, 'محمود خليل الحصري');
      expect(reciterByCode('maher-muaiqly/r3')?.style, ReciterStyle.mujawwad);
      expect(reciterByCode('nobody/r9'), isNull);
      expect(reciterByCode(null), isNull);
    });
  });

  group('التوقيت: البحث عن الآية والكلمة', () {
    test('اللحظة جوّه آية بترجع الآية الصح، واللحظة برّه التوقيت بترجع null', () {
      final SurahTimings timings = _sampleTimings();
      expect(timings.ayahAt(0)?.ayah, 1);
      expect(timings.ayahAt(4999)?.ayah, 1);
      expect(timings.ayahAt(5000)?.ayah, 2);
      expect(timings.ayahAt(10999)?.ayah, 2);
      // وقفة بين ١١٠٠٠ و١١٥٠٠: مفيش آية بتتسمع، فمفيش تظليل ملفّق.
      expect(timings.ayahAt(11200), isNull);
      expect(timings.ayahAt(16000), isNull);
      expect(timings.ayahAt(-1), isNull);
    });

    test('بعد نهاية آخر آية، التظليل بيفضل على آخر آية لحد ما الصوت يخلص', () {
      final SurahTimings timings = _sampleTimings();
      expect(timings.ayahAt(16000), isNull);
      expect(timings.ayahAtOrLast(16000)?.ayah, 3);
      expect(timings.ayahAtOrLast(999999)?.ayah, 3);
      // في وقفة جوّه السورة، التظليل بيتطفي زي ما هو.
      expect(timings.ayahAtOrLast(11200), isNull);
      expect(SurahTimings.none(1, 'x/r1').ayahAtOrLast(500), isNull);
    });

    test('توقيت فاضي (بدون تتبع آية) ما بيرجعش أي آية ولا أي كلمة', () {
      final SurahTimings none = SurahTimings.none(1, 'x/r1');
      expect(none.hasAyahTimings, isFalse);
      expect(none.hasWordTimings, isFalse);
      expect(none.ayahAt(0), isNull);
      expect(none.ayahAt(999999), isNull);
      expect(none.wordsAt(0), isEmpty);
    });

    test('الكلمة اللي بتتسمع في اللحظة دي، مع احتمال كلمتين متداخلتين', () {
      final SurahTimings timings = _sampleTimings(withWords: true);
      expect(timings.wordsAt(0).map((WordTiming w) => w.word), <int>[1]);
      expect(timings.wordsAt(899).single.word, 1);
      expect(timings.wordsAt(900).single.word, 2);
      expect(timings.wordsAt(3000), isEmpty);
      // كلمتين في آيتين مختلفتين في نفس اللحظة مش بيحصلوا، بس لو حصل بنرجّع الاتنين.
      expect(timings.wordsAt(5000).single.ayah, 2);
    });

    test('قراءة رد المصدر: أرقام الآيات والكلمات زي ما هي، والبسملة آية ٠', () {
      final SurahTimings timings = SurahTimings.fromAyahJson(
        <String, dynamic>{
          'data': <String, dynamic>{
            'surah': 1,
            'complete': true,
            'ayahs': <dynamic>[
              <dynamic>[0, 0, 900],
              <dynamic>[1, 900, 5000],
              <dynamic>[2, 5000, 9000],
            ],
          },
        },
        surah: 1,
        reciterCode: 'x/r1',
      );
      expect(timings.ayahs.length, 3);
      expect(timings.ayahs.first.ayah, SurahTimings.basmalahAyah);
      expect(timings.ayahAt(950)?.ayah, 1);
      expect(timings.ayahAt(6000)?.ayah, 2);
    });

    test('قراءة توقيت الكلمات بتقرأ التكرار والنص المصاحب', () {
      final SurahTimings timings = SurahTimings.fromWordJson(
        <String, dynamic>{
          'data': <String, dynamic>{
            'surah': 4,
            'words': <dynamic>[
              <dynamic>[1, 1, 0, 900, 1],
              <dynamic>[1, 2, 900, 1800, 1],
              <dynamic>[1, 1, 1800, 2700, 2],
            ],
            'estimated': <dynamic>[],
            'text': <String, dynamic>{
              'ayahs': <dynamic>[
                <dynamic>[
                  1,
                  <dynamic>[
                    <dynamic>[1, 'يَٰٓأَيُّهَا', 'ياأيها', 9628],
                    <dynamic>[2, 'ٱلنَّاسُ', 'الناس', 9629],
                  ],
                ],
              ],
            },
          },
        },
        surah: 4,
        reciterCode: 'x/r1',
      );
      expect(timings.level, TimingLevel.word);
      expect(timings.words.length, 3);
      expect(timings.words.last.occurrence, 2);
      expect(timings.wordTexts[1], <String>['يَٰٓأَيُّهَا', 'ٱلنَّاسُ']);
      expect(timings.wordsAt(2000).single.occurrence, 2);
    });
  });

  group('محاذاة كلمات المصدر مع نص التطبيق', () {
    test('نفس الترتيب: كل كلمة بتاخد مكانها', () {
      final TimingAlignment alignment = TimingAlignment.align(
        appWords: <String>['الحمد', 'لله', 'رب', 'العالمين'],
        timingWords: <String>['الحمد', 'لله', 'رب', 'العالمين'],
      );
      expect(alignment.isUsable, isTrue);
      expect(alignment.ratio, 1.0);
      expect(alignment.rangeOf(1), (start: 0, endExclusive: 1));
      expect(alignment.rangeOf(4), (start: 3, endExclusive: 4));
    });

    test('البسملة في أول الآية في نص التطبيق بتتخطى من غير ما تلخبط الباقي', () {
      final TimingAlignment alignment = TimingAlignment.align(
        appWords: <String>['بسم', 'الله', 'الرحمن', 'الرحيم', 'الم'],
        timingWords: <String>['الم'],
      );
      expect(alignment.isUsable, isTrue);
      expect(alignment.rangeOf(1), (start: 4, endExclusive: 5));
    });

    test('علامة وقف زيادة في نص التطبيق مش بتوقف المحاذاة', () {
      final TimingAlignment alignment = TimingAlignment.align(
        appWords: <String>['ذلك', 'ۖ', 'الكتاب', 'لا', 'ريب'],
        timingWords: <String>['ذلك', 'الكتاب', 'لا', 'ريب'],
      );
      expect(alignment.isUsable, isTrue);
      expect(alignment.rangeOf(2), (start: 2, endExclusive: 3));
      expect(alignment.rangeOf(4), (start: 4, endExclusive: 5));
    });

    test('نص مختلف تمامًا بيرجع محاذاة مش صالحة، فالآية بترجع لتتبع الآية', () {
      final TimingAlignment alignment = TimingAlignment.align(
        appWords: <String>['الحمد', 'لله'],
        timingWords: <String>['شيء', 'آخر', 'تمامًا'],
      );
      expect(alignment.isUsable, isFalse);
    });
  });

  group('تحكم التلاوة: من اللحظة للتظليل', () {
    late Directory tempDir;
    late QuranAudioDownloads downloads;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('reda-audio-test');
      downloads = QuranAudioDownloads(
        rootDirectory: tempDir,
        api: FakeApi(),
        connection: FakeConnectionProbe(ConnectionKind.wifi),
        fetcher: (Uri uri, {void Function(int, int?)? onProgress}) async =>
            List<int>.filled(1024, 0),
      );
      await downloads.load();
    });

    tearDown(() async {
      QuranAudioController.wordHighlightEnabled = false;
      await tempDir.delete(recursive: true);
    });

    test('تظليل الآية بيتحرك مع الموضع الحقيقي', () async {
      final FakeAudioOutput output = FakeAudioOutput();
      final QuranAudioController controller = QuranAudioController(
        api: FakeApi(timings: _sampleTimings()),
        output: output,
        downloads: downloads,
      );
      final List<Ayah> ayahs = <Ayah>[
        _ayah(1, 1, 'بسم الله الرحمن', 0),
        _ayah(1, 2, 'الحمد لله', 1),
        _ayah(1, 3, 'الرحمن الرحيم', 2),
      ];

      await controller.startSurah(surah: 1, ayahs: ayahs);
      expect(controller.status, RecitationPlaybackStatus.playing);
      expect(controller.hasTimings, isTrue);

      output.emitPosition(const Duration(milliseconds: 1000));
      await Future<void>.delayed(Duration.zero);
      expect(controller.highlight.ayah, 1);
      expect(controller.isWordLevel, isFalse);

      output.emitPosition(const Duration(milliseconds: 6000));
      await Future<void>.delayed(Duration.zero);
      expect(controller.highlight.ayah, 2);

      output.emitPosition(const Duration(milliseconds: 11200));
      await Future<void>.delayed(Duration.zero);
      expect(controller.highlight.isEmpty, isTrue);

      controller.dispose();
    });

    test('تتبّع الكلمات لما يتفعّل بيظلل الكلمة من التوقيت الحقيقي', () async {
      QuranAudioController.wordHighlightEnabled = true;
      final FakeAudioOutput output = FakeAudioOutput();
      final QuranAudioController controller = QuranAudioController(
        api: FakeApi(timings: _sampleTimings(withWords: true)),
        output: output,
        downloads: downloads,
      );
      final List<Ayah> ayahs = <Ayah>[
        _ayah(1, 1, 'بسم الله الرحمن', 0),
        _ayah(1, 2, 'الحمد لله', 1),
      ];

      await controller.startSurah(surah: 1, ayahs: ayahs);
      expect(controller.isWordLevel, isTrue);

      output.emitPosition(const Duration(milliseconds: 1000));
      await Future<void>.delayed(Duration.zero);
      expect(controller.highlight.ayah, 1);
      expect(controller.highlight.wordRanges, <({int start, int endExclusive})>[
        (start: 1, endExclusive: 2),
      ]);

      controller.dispose();
    });

    test('السورة اللي مفيهاش توقيت: بتشتغل من غير تظليل وبتقول بدون تتبع', () async {
      final FakeAudioOutput output = FakeAudioOutput();
      final QuranAudioController controller = QuranAudioController(
        api: FakeApi(timings: SurahTimings.none(1, kDefaultReciter.code)),
        output: output,
        downloads: downloads,
      );

      await controller.startSurah(
        surah: 1,
        ayahs: <Ayah>[_ayah(1, 1, 'بسم الله الرحمن', 0)],
      );

      expect(controller.status, RecitationPlaybackStatus.playing);
      expect(controller.hasTimings, isFalse);
      output.emitPosition(const Duration(milliseconds: 3000));
      await Future<void>.delayed(Duration.zero);
      expect(controller.highlight.isEmpty, isTrue);
      expect(controller.highlight.wordRanges, isEmpty);
      expect(kNoAyahTrackingLabel, 'بدون تتبع آية');

      controller.dispose();
    });
  });

  group('شاشة القراءة مع التلاوة', () {
    late Directory tempDir;
    late QuranAudioDownloads downloads;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      QuranStore.resetForTest();
      tempDir = await Directory.systemTemp.createTemp('reda-widget-test');
      downloads = QuranAudioDownloads(
        rootDirectory: tempDir,
        api: FakeApi(timings: _sampleTimings()),
        connection: FakeConnectionProbe(ConnectionKind.wifi),
      );
      await downloads.load();
    });

    tearDown(() async {
      QuranAudioController.wordHighlightEnabled = false;
      await tempDir.delete(recursive: true);
    });

    testWidgets('الشريط بيظهر باسم القارئ، والآية اللي بتتسمع بتتظلل فعلًا', (
      WidgetTester tester,
    ) async {
      final FakeAudioOutput output = FakeAudioOutput();
      final QuranAudioController controller = QuranAudioController(
        api: FakeApi(timings: _sampleTimings()),
        output: output,
        downloads: downloads,
      );
      final QuranStore store = await QuranStore.instance();
      final QuranRepository repository = _testRepository();
      final List<Ayah> ayahs = repository.ayahsOfSurah(1);

      await tester.pumpWidget(MaterialApp(
        home: QuranReaderScreen(
          repository: repository,
          store: store,
          ayahs: ayahs,
          title: 'سورة الفاتحة',
          showSurahHeader: true,
          audioController: controller,
          audioDownloads: downloads,
        ),
      ));
      await tester.pump();

      // الشريط فيه اسم القارئ وزر التشغيل وسطر المصدر.
      expect(find.text(kDefaultReciter.name), findsOneWidget);
      expect(find.byIcon(Icons.play_circle_fill), findsOneWidget);
      expect(find.textContaining('mp3quran.net'), findsOneWidget);

      await controller.startSurah(surah: 1, ayahs: ayahs);
      output.emitPosition(const Duration(milliseconds: 6000));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // التظليل بيتطبق على نص الآية التانية (خلفية على الـ TextSpan).
      final Iterable<RichText> texts = tester.widgetList<RichText>(find.byType(RichText));
      final bool anyHighlighted = texts.any((RichText rich) {
        bool found = false;
        rich.text.visitChildren((InlineSpan span) {
          if (span is TextSpan && span.style?.backgroundColor != null) {
            found = true;
          }
          return true;
        });
        return found;
      });
      expect(anyHighlighted, isTrue);

      controller.dispose();
    });

    testWidgets('السورة بدون توقيت: الشريط بيكتب بدون تتبع آية', (
      WidgetTester tester,
    ) async {
      final FakeAudioOutput output = FakeAudioOutput();
      final QuranAudioController controller = QuranAudioController(
        api: FakeApi(timings: SurahTimings.none(1, kDefaultReciter.code)),
        output: output,
        downloads: downloads,
      );
      final QuranStore store = await QuranStore.instance();
      final QuranRepository repository = _testRepository();

      await tester.pumpWidget(MaterialApp(
        home: QuranReaderScreen(
          repository: repository,
          store: store,
          ayahs: repository.ayahsOfSurah(1),
          title: 'سورة الفاتحة',
          audioController: controller,
          audioDownloads: downloads,
        ),
      ));
      await tester.pump();

      expect(find.textContaining(kNoAyahTrackingLabel), findsOneWidget);
      controller.dispose();
    });
  });

  group('حالة التنزيل', () {
    late Directory tempDir;
    late FakeApi api;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('reda-download-test');
      api = FakeApi(timings: _sampleTimings());
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    QuranAudioDownloads build({List<int>? bytes, Object? throwError}) {
      return QuranAudioDownloads(
        rootDirectory: tempDir,
        api: api,
        connection: FakeConnectionProbe(ConnectionKind.wifi),
        fetcher: (Uri uri, {void Function(int, int?)? onProgress}) async {
          onProgress?.call(512, 1024);
          if (throwError != null) throw throwError;
          return bytes ?? List<int>.filled(1024, 7);
        },
      );
    }

    test('من مش منزّلة لجاري التنزيل لجاهزة، وبعدها بتتحذف وترجع مش منزّلة', () async {
      final QuranAudioDownloads downloads = build();
      await downloads.load();
      final QuranReciter reciter = kDefaultReciter;
      const int surah = 1;

      expect(downloads.statusOf(reciter, surah), DownloadStatus.none);
      expect(downloads.totalBytes, 0);

      final Future<void> running = downloads.download(reciter, surah);
      // التنزيل بيسأل عن نوع الاتصال الأول، فالحالة بتتحوّل بعد أول دورة.
      await Future<void>.delayed(Duration.zero);
      expect(downloads.statusOf(reciter, surah), DownloadStatus.downloading);
      await running;

      expect(downloads.statusOf(reciter, surah), DownloadStatus.ready);
      expect(downloads.entries.length, 1);
      expect(downloads.totalBytes, greaterThan(0));
      expect(downloads.localAudioPath(reciter, surah), isNotNull);
      expect(await File(downloads.localAudioPath(reciter, surah)!).exists(), isTrue);

      // التوقيت بينزل مع الصوت، فالتظليل شغال بدون إنترنت.
      final SurahTimings? offline = await downloads.localTimings(reciter, surah);
      expect(offline, isNotNull);
      expect(offline!.ayahAt(6000)?.ayah, 2);

      await downloads.delete(reciter, surah);
      expect(downloads.statusOf(reciter, surah), DownloadStatus.none);
      expect(downloads.totalBytes, 0);
      expect(await File(downloads.localAudioPath(reciter, surah) ?? '').exists(), isFalse);
    });

    test('السجل بيفضل بعد إعادة الفتح، والملف اللي اتشال من بره بيتشال من السجل', () async {
      final QuranAudioDownloads first = build();
      await first.load();
      await first.download(kDefaultReciter, 1);
      final String path = first.localAudioPath(kDefaultReciter, 1)!;

      final QuranAudioDownloads second = build();
      await second.load();
      expect(second.statusOf(kDefaultReciter, 1), DownloadStatus.ready);
      expect(second.entries.length, 1);

      await File(path).delete();
      final QuranAudioDownloads third = build();
      await third.load();
      expect(third.statusOf(kDefaultReciter, 1), DownloadStatus.none);
    });

    test('التنزيل الفاشل بيرجع حالة فشل مع سبب، ومش بيسجّل حاجة', () async {
      final QuranAudioDownloads downloads =
          build(throwError: const QuranAudioException('الشبكة وقعت'));
      await downloads.load();

      await expectLater(
        downloads.download(kDefaultReciter, 1),
        throwsA(isA<QuranAudioException>()),
      );
      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.failed);
      expect(downloads.errorOf(kDefaultReciter, 1), 'الشبكة وقعت');
      expect(downloads.entries, isEmpty);
      expect(downloads.totalBytes, 0);
    });

    test('ملف صوت فاضي بيتعامل كفشل، مش كتنزيل ناجح', () async {
      final QuranAudioDownloads downloads = build(bytes: <int>[]);
      await downloads.load();
      await expectLater(
        downloads.download(kDefaultReciter, 1),
        throwsA(isA<QuranAudioException>()),
      );
      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.failed);
    });

    test('السورة اللي مفيهاش توقيت بتنزل صوت بس، وبنسجّل إنها بدون تتبع', () async {
      api = FakeApi(timings: SurahTimings.none(1, kDefaultReciter.code));
      final QuranAudioDownloads downloads = build();
      await downloads.load();
      await downloads.download(kDefaultReciter, 1);

      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.ready);
      expect(downloads.entries.single.hasTimings, isFalse);
      expect(await downloads.localTimings(kDefaultReciter, 1), isNull);
    });

    test('التنزيل اللي هيتعدّى سقف المساحة بيترفض قبل ما ينزل أي بايت', () async {
      api = FakeApi(
        timings: _sampleTimings(),
        bytes: QuranAudioDownloads.capBytes + 1,
      );
      int fetchCalls = 0;
      final QuranAudioDownloads downloads = QuranAudioDownloads(
        rootDirectory: tempDir,
        api: api,
        connection: FakeConnectionProbe(ConnectionKind.wifi),
        fetcher: (Uri uri, {void Function(int, int?)? onProgress}) async {
          fetchCalls++;
          return List<int>.filled(8, 0);
        },
      );
      await downloads.load();

      await expectLater(
        downloads.download(kDefaultReciter, 1),
        throwsA(isA<QuranAudioException>()),
      );
      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.failed);
      expect(fetchCalls, 0);
      expect(downloads.totalBytes, 0);
    });
  });

  group('تنزيل التلاوات على الواي فاي بس', () {
    late Directory tempDir;
    late FakeApi api;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('reda-audio-guard-test');
      api = FakeApi(timings: _sampleTimings(), bytes: 4 * 1024 * 1024);
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    QuranAudioDownloads build(ConnectionKind kind) {
      return QuranAudioDownloads(
        rootDirectory: tempDir,
        api: api,
        connection: FakeConnectionProbe(kind),
        fetcher: (Uri uri, {void Function(int, int?)? onProgress}) async {
          onProgress?.call(512, 1024);
          return List<int>.filled(1024, 7);
        },
      );
    }

    test('على بيانات الموبايل مفيش تنزيل من غير سؤال', () async {
      final QuranAudioDownloads downloads = build(ConnectionKind.mobile);
      await downloads.load();

      expect(
        await downloads.requestDownload(kDefaultReciter, 1),
        DownloadStart.needsWifi,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.none);
      expect(downloads.entries, isEmpty);
    });

    test('لو نوع الاتصال مش معروف، الأمان هو الافتراضي: مفيش تنزيل', () async {
      for (final ConnectionKind kind in <ConnectionKind>[
        ConnectionKind.unknown,
        ConnectionKind.none,
      ]) {
        final QuranAudioDownloads downloads = build(kind);
        await downloads.load();

        expect(
          await downloads.requestDownload(kDefaultReciter, 1),
          DownloadStart.needsWifi,
          reason: 'الحالة $kind ماينفعش تنزّل',
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(downloads.entries, isEmpty);
      }
    });

    test('التنزيل المباشر من غير موافقة بيتوقف على البيانات', () async {
      final QuranAudioDownloads downloads = build(ConnectionKind.mobile);
      await downloads.load();

      await downloads.download(kDefaultReciter, 1);

      expect(downloads.entries, isEmpty);
      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.none);
      expect(downloads.noticeOf(kDefaultReciter, 1), contains('بيانات الموبايل'));
    });

    test('الموافقة الصريحة بتنزّل على البيانات', () async {
      final QuranAudioDownloads downloads = build(ConnectionKind.mobile);
      await downloads.load();

      await downloads.downloadOnMobileData(kDefaultReciter, 1);

      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.ready);
      expect(downloads.noticeOf(kDefaultReciter, 1), isNull);
    });

    test('على الواي فاي التنزيل بيمشي عادي', () async {
      final QuranAudioDownloads downloads = build(ConnectionKind.wifi);
      await downloads.load();

      expect(
        await downloads.requestDownload(kDefaultReciter, 1),
        DownloadStart.started,
      );
      for (int i = 0; i < 50; i++) {
        if (downloads.statusOf(kDefaultReciter, 1) == DownloadStatus.ready) break;
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.ready);
    });

    test('رفض التنزيل على البيانات بيسيبها مش منزّلة ويقول السبب', () async {
      final QuranAudioDownloads downloads = build(ConnectionKind.mobile);
      await downloads.load();

      downloads.declineDownload(kDefaultReciter, 1);

      expect(downloads.entries, isEmpty);
      expect(downloads.statusOf(kDefaultReciter, 1), DownloadStatus.none);
      expect(downloads.noticeOf(kDefaultReciter, 1), contains('محتاجة واي فاي'));
    });

    test('الحجم التقريبي بيتجاب قبل ما المستخدم يوافق، ومن غير تنزيل', () async {
      final QuranAudioDownloads downloads = build(ConnectionKind.mobile);
      await downloads.load();

      expect(await downloads.estimatedBytesFor(kDefaultReciter, 1), 4 * 1024 * 1024);
      expect(api.surahAudioCalls, 1);
      expect(downloads.entries, isEmpty);
    });

    test('لو المصدر ما ردّش على سؤال الحجم، بنقول الحقيقة بدل رقم مخترع', () async {
      api.throwOnAudio = const QuranAudioException('الشبكة وقعت');
      final QuranAudioDownloads downloads = build(ConnectionKind.mobile);
      await downloads.load();

      expect(await downloads.estimatedBytesFor(kDefaultReciter, 1), isNull);
    });
  });
}
