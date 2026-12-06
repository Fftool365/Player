import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'data.dart';

class PlayerController extends ChangeNotifier {
  PlayerController() {
    _p.currentIndexStream.listen((i) {
      index = i;
      notifyListeners();
    });
    _p.playerStateStream.listen((s) {
      playing = s.playing && s.processingState != ProcessingState.completed;
      notifyListeners();
    });
    _p.shuffleModeEnabledStream.listen((v) {
      shuffle = v;
      notifyListeners();
    });
    _p.loopModeStream.listen((v) {
      loop = v;
      notifyListeners();
    });
  }

  final AudioPlayer _p = AudioPlayer();
  List<Track> queue = const [];
  int? index;
  bool playing = false;
  bool shuffle = false;
  LoopMode loop = LoopMode.off;

  Track? get current =>
      (index != null && index! >= 0 && index! < queue.length) ? queue[index!] : null;

  Stream<Duration> get position => _p.positionStream;

  Future<void> play(List<Track> tracks, int start, {bool shuffled = false}) async {
    queue = tracks;
    await _p.setShuffleModeEnabled(shuffled);
    await _p.setAudioSource(
      ConcatenatingAudioSource(children: [
        for (final t in tracks)
          AudioSource.uri(
            Uri.parse(t.uri),
            tag: MediaItem(
              id: '${t.id}',
              title: t.title,
              artist: t.artist,
              album: t.album,
              duration: Duration(milliseconds: t.durationMs),
            ),
          ),
      ]),
      initialIndex: start,
      initialPosition: Duration.zero,
    );
    if (shuffled) await _p.shuffle();
    _p.play(); // не ждём: Future завершается только вместе с воспроизведением
  }

  Future<void> toggle() async {
    if (_p.processingState == ProcessingState.completed) {
      await _p.seek(Duration.zero, index: 0);
    }
    playing ? _p.pause() : _p.play();
  }

  Future<void> next() => _p.seekToNext();

  Future<void> previous() async {
    if (_p.position > const Duration(seconds: 3)) {
      await _p.seek(Duration.zero);
    } else {
      await _p.seekToPrevious();
    }
  }

  Future<void> seek(Duration d) => _p.seek(d);

  Future<void> toggleShuffle() async {
    final on = !shuffle;
    await _p.setShuffleModeEnabled(on);
    if (on) await _p.shuffle();
  }

  Future<void> cycleLoop() => _p.setLoopMode(
      loop == LoopMode.off ? LoopMode.all : loop == LoopMode.all ? LoopMode.one : LoopMode.off);
}
