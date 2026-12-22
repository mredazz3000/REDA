/// خدمة الصوت: التلاوة بتفضل شغالة والشاشة مقفولة، وأزرار التحكم بتظهر
/// في الإشعار وعلى شاشة القفل.
///
/// [QuranAudioController] بيفضل هو الطبقة اللي الشاشة بتكلّمها؛ الملف ده بس
/// بيوصل الصوت بنظام أندرويد من وراه.
library;

import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'quran_audio_controller.dart';

/// المقبض العالمي للخدمة. بيتظبط مرة واحدة عند تشغيل التطبيق.
QuranMediaHandler? quranAudioHandler;

/// بيجهّز خدمة الصوت. لو فشلت لأي سبب، التطبيق بيكمّل بالتشغيل العادي.
Future<QuranMediaHandler?> initQuranAudioService() async {
  if (quranAudioHandler != null) return quranAudioHandler;
  try {
    quranAudioHandler = await AudioService.init(
      builder: QuranMediaHandler.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.mredazz.reda.quran',
        androidNotificationChannelName: 'تلاوة القرآن',
        androidNotificationChannelDescription: 'التحكم في تلاوة القرآن',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: true,
        androidNotificationIcon: 'mipmap/ic_launcher',
      ),
    );
  } catch (error) {
    debugPrint('تعذّر تشغيل خدمة الصوت: $error');
    quranAudioHandler = null;
  }
  return quranAudioHandler;
}

/// مشغّل التلاوة اللي بيعيش بره الشاشة.
///
/// بيملك مشغّل just_audio، وبينشر حالته لنظام أندرويد (إشعار + شاشة قفل)،
/// وبيتعامل مع فقدان تركيز الصوت والمكالمات وخلع السماعة.
class QuranMediaHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  QuranMediaHandler();

  // المشغّل بيتعمل عند أول استخدام، عشان الاختبارات تقدر تجرّب منطق التحكم
  // من غير منصّة صوت.
  AudioPlayer? _playerInstance;
  AudioPlayer get _player => _playerInstance ??= AudioPlayer();
  final StreamController<void> _completed = StreamController<void>.broadcast();

  AudioSession? _session;
  QuranAudioController? _controller;
  String? _surahName;
  String? _reciterName;
  int? _surah;
  int? _ayah;
  bool _playing = false;
  bool _resumeAfterInterruption = false;

  /// موضع التشغيل، للتظليل وللتقدّم في الشاشة.
  Stream<Duration> get positionStream => _player.positionStream;

  /// هل الصوت شغّال.
  Stream<bool> get playingStream => _player.playingStream;

  /// انتهاء السورة.
  Stream<void> get completedStream => _completed.stream;

  AudioPlayer get player => _player;

  /// بيربط المشغّل اللي الشاشة بتستخدمه، عشان التالي والسابق يتحركوا مع التوقيت.
  void attach(QuranAudioController controller) => _controller = controller;

  /// بيربط أحداث النظام مرة واحدة.
  Future<void> ensureReady() async {
    if (_session != null) return;
    final AudioSession session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    _session = session;

    // المكالمات وفقدان تركيز الصوت: بنوقف، وبنكمّل بس لو الوقفة كانت مؤقتة.
    session.interruptionEventStream.listen((AudioInterruptionEvent event) {
      if (event.begin) {
        if (event.type == AudioInterruptionType.duck) {
          unawaited(_player.setVolume(0.3));
          return;
        }
        _resumeAfterInterruption = _playing;
        unawaited(pause());
        return;
      }
      if (event.type == AudioInterruptionType.duck) {
        unawaited(_player.setVolume(1));
        return;
      }
      if (event.type == AudioInterruptionType.pause && _resumeAfterInterruption) {
        unawaited(play());
      }
      _resumeAfterInterruption = false;
    });

    // خلع السماعة: بنوقف ومش بنكمّل لوحدنا.
    session.becomingNoisyEventStream.listen((_) {
      _resumeAfterInterruption = false;
      unawaited(pause());
    });

    _player.playingStream.listen((bool playing) {
      _playing = playing;
      _publish();
    });
    _player.positionStream.listen((_) => _publish());
    _player.processingStateStream.listen((ProcessingState state) {
      if (state == ProcessingState.completed && !_completed.isClosed) {
        _completed.add(null);
        _publish();
      }
    });
  }

  /// يحمّل مصدر صوت ويحدّث الإشعار باسم السورة والقارئ.
  Future<void> loadSource(
    String source, {
    required int surah,
    required String surahName,
    required String reciterName,
    Duration? duration,
  }) async {
    await ensureReady();
    _surah = surah;
    _surahName = surahName;
    _reciterName = reciterName;
    _ayah = null;
    _publishMediaItem(duration: duration);
    if (source.startsWith('http://') || source.startsWith('https://')) {
      await _player.setUrl(source);
    } else {
      await _player.setFilePath(source);
    }
    _publish();
  }

  /// بيحدّث الآية اللي بتتسمع دلوقتي في الإشعار.
  void setCurrentAyah(int ayah) {
    if (_ayah == ayah) return;
    _ayah = ayah;
    _publishMediaItem();
  }

  void _publishMediaItem({Duration? duration}) {
    final String? surahName = _surahName;
    if (surahName == null) return;
    final int? ayah = _ayah;
    mediaItem.add(
      MediaItem(
        id: 'surah:${_surah ?? 0}:${_reciterName ?? ''}',
        album: 'القرآن الكريم',
        title: ayah == null ? 'سورة $surahName' : 'سورة $surahName · آية $ayah',
        artist: _reciterName ?? '',
        duration: duration ?? _player.duration,
        extras: <String, dynamic>{'surah': _surah, 'ayah': ayah},
      ),
    );
  }

  void _publish() {
    final bool playing = _playing || _player.playing;
    playbackState.add(
      PlaybackState(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const <MediaAction>{
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const <int>[0, 1, 2],
        processingState: switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: 0,
      ),
    );
  }

  @override
  Future<void> play() async {
    await ensureReady();
    // just_audio.play() بيرجع بعد نهاية التشغيل، فمش بنستناه.
    unawaited(_player.play());
  }

  @override
  Future<void> pause() async {
    await _player.pause();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    final QuranAudioController? controller = _controller;
    if (controller == null) return;
    await controller.skipToNextAyah();
  }

  @override
  Future<void> skipToPrevious() async {
    final QuranAudioController? controller = _controller;
    if (controller == null) return;
    await controller.skipToPreviousAyah();
  }

  @override
  Future<void> stop() async {
    await _player.pause();
    await super.stop();
    _publish();
  }

  Future<void> dispose() async {
    await _completed.close();
    await _playerInstance?.dispose();
  }
}

/// مخرج صوت بيمرّ على خدمة الصوت، فالتحكم بيشتغل والشاشة مقفولة.
class AudioServiceOutput extends AudioOutput {
  AudioServiceOutput(this.handler);

  final QuranMediaHandler handler;
  AudioTrackInfo? _info;

  @override
  void describe(AudioTrackInfo info) => _info = info;

  @override
  Future<void> setSource(String source) async {
    final AudioTrackInfo? info = _info;
    if (info == null) {
      await handler.loadSource(
        source,
        surah: 0,
        surahName: 'القرآن الكريم',
        reciterName: '',
      );
      return;
    }
    await handler.loadSource(
      source,
      surah: info.surah,
      surahName: info.surahName,
      reciterName: info.reciterName,
    );
  }

  @override
  Future<void> play() => handler.play();

  @override
  Future<void> pause() => handler.pause();

  @override
  Future<void> seek(Duration position) => handler.seek(position);

  @override
  Stream<Duration> get positionStream => handler.positionStream;

  @override
  Stream<bool> get playingStream => handler.playingStream;

  @override
  Stream<void> get completedStream => handler.completedStream;

  @override
  Future<void> dispose() async {}
}
