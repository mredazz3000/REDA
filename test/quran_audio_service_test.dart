import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reda/quran/quran_audio_api.dart';
import 'package:reda/quran/quran_audio_catalogue.dart';
import 'package:reda/quran/quran_audio_controller.dart';
import 'package:reda/quran/quran_audio_downloads.dart';
import 'package:reda/quran/quran_audio_service.dart';
import 'package:reda/quran/quran_models.dart';
import 'package:reda/quran/quran_timings.dart';

/// اختبارات الجزء اللي ينفع يتجرّب من غير تليفون:
/// منطق التالي/السابق، والوصف اللي بيتعرض في الإشعار.
///
/// اللي مش هنا ومحتاج جهاز حقيقي: الإشعار نفسه، وشاشة القفل،
/// وتركيز الصوت، والمكالمات، وخلع السماعة.

class _FakeOutput extends AudioOutput {
  String? source;
  bool playing = false;
  final List<Duration> seeks = <Duration>[];
  final List<AudioTrackInfo> described = <AudioTrackInfo>[];

  final StreamController<Duration> _position = StreamController<Duration>.broadcast();
  final StreamController<bool> _playing = StreamController<bool>.broadcast();
  final StreamController<void> _completed = StreamController<void>.broadcast();

  @override
  void describe(AudioTrackInfo info) => described.add(info);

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
    await _position.close();
    await _playing.close();
    await _completed.close();
  }
}

class _FakeApi implements QuranAudioApi {
  @override
  Future<SurahAudioInfo> surahAudio(QuranReciter reciter, int surah) async =>
      SurahAudioInfo(url: 'https://example.test/$surah.mp3', levels: const <TimingLevel>{TimingLevel.ayah}, bytes: 1024);

  @override
  Future<SurahTimings> surahTimings(
    QuranReciter reciter,
    int surah, {
    Set<TimingLevel> levels = const <TimingLevel>{TimingLevel.ayah},
  }) async {
    return SurahTimings(
      surah: surah,
      reciterCode: reciter.code,
      level: TimingLevel.ayah,
      ayahs: const <AyahTiming>[
        AyahTiming(ayah: 1, startMs: 0, endMs: 5000),
        AyahTiming(ayah: 2, startMs: 5000, endMs: 11000),
        AyahTiming(ayah: 3, startMs: 11500, endMs: 16000),
      ],
      words: const <WordTiming>[],
      wordTexts: const <int, List<String>>{},
    );
  }

  @override
  void close() {}
}

List<Ayah> _ayahs() => <Ayah>[
      const Ayah(surah: 1, number: 1, text: 'بِسْمِ ٱللَّهِ', index: 0),
      const Ayah(surah: 1, number: 2, text: 'ٱلْحَمْدُ لِلَّهِ', index: 1),
      const Ayah(surah: 1, number: 3, text: 'ٱلرَّحْمَٰنِ ٱلرَّحِيمِ', index: 2),
    ];

void main() {
  late Directory tempDir;
  late _FakeOutput output;
  late QuranAudioController controller;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('reda_audio_service_test');
    output = _FakeOutput();
    controller = QuranAudioController(
      api: _FakeApi(),
      output: output,
      downloads: QuranAudioDownloads(rootDirectory: tempDir, api: _FakeApi()),
    );
    await controller.startSurah(
      surah: 1,
      ayahs: _ayahs(),
      startAyah: 1,
      surahName: 'الفاتحة',
    );
  });

  tearDown(() async {
    controller.dispose();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('الوصف اللي بيظهر في الإشعار فيه اسم السورة والقارئ', () {
    expect(output.described, isNotEmpty);
    final AudioTrackInfo info = output.described.first;
    expect(info.surah, 1);
    expect(info.surahName, 'الفاتحة');
    expect(info.reciterName, isNotEmpty);
  });

  test('زر التالي بينقل للآية اللي بعدها', () async {
    final bool moved = await controller.skipToNextAyah();
    expect(moved, isTrue);
    expect(output.seeks.last, const Duration(milliseconds: 5000));
  });

  test('زر السابق بينقل للآية اللي قبلها', () async {
    await controller.skipToNextAyah();
    final bool moved = await controller.skipToPreviousAyah();
    expect(moved, isTrue);
    expect(output.seeks.last, Duration.zero);
  });

  test('آخر آية: زر التالي ما بينقلش ولا بيكسر حاجة', () async {
    await controller.seekToAyah(3);
    final bool moved = await controller.skipToNextAyah();
    expect(moved, isFalse);
  });

  test('أول آية: زر السابق ما بينقلش', () async {
    final bool moved = await controller.skipToPreviousAyah();
    expect(moved, isFalse);
  });

  test('أزرار شاشة القفل بتوصل للمشغّل', () async {
    final QuranMediaHandler handler = QuranMediaHandler();
    addTearDown(handler.dispose);
    handler.attach(controller);

    await handler.skipToNext();
    expect(output.seeks.last, const Duration(milliseconds: 5000));

    await handler.skipToPrevious();
    expect(output.seeks.last, Duration.zero);
  });
}
