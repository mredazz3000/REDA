/// مخرج الصوت الحقيقي، مبني على just_audio.
///
/// منفصل عن [QuranAudioController] عشان المنطق (التوقيت والتظليل وحالة التنزيل)
/// يبقى قابل للاختبار من غير منصّة صوت.
library;

import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'quran_audio_controller.dart';

/// يشغّل روابط الشبكة وملفات الجهاز.
class JustAudioOutput implements AudioOutput {
  JustAudioOutput({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  final StreamController<void> _completed = StreamController<void>.broadcast();

  @override
  Future<void> setSource(String source) async {
    if (source.startsWith('http://') || source.startsWith('https://')) {
      await _player.setUrl(source);
    } else {
      await _player.setFilePath(source);
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Stream<void> get completedStream {
    _player.processingStateStream.listen((ProcessingState state) {
      if (state == ProcessingState.completed && !_completed.isClosed) {
        _completed.add(null);
      }
    });
    return _completed.stream;
  }

  @override
  Future<void> dispose() async {
    await _completed.close();
    await _player.dispose();
  }
}
