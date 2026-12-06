import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.durationMs,
    required this.uri,
  });

  final int id;
  final String title;
  final String artist;
  final String album;
  final int albumId;
  final int durationMs;
  final String uri;

  factory Track.fromMap(Map<dynamic, dynamic> m) {
    String clean(dynamic v, String fallback) {
      final s = (v as String?)?.trim() ?? '';
      return (s.isEmpty || s == '<unknown>') ? fallback : s;
    }

    return Track(
      id: (m['id'] as num).toInt(),
      title: clean(m['title'], 'Без\u00A0названия'),
      artist: clean(m['artist'], 'Неизвестный исполнитель'),
      album: clean(m['album'], 'Неизвестный альбом'),
      albumId: (m['albumId'] as num).toInt(),
      durationMs: (m['duration'] as num).toInt(),
      uri: m['uri'] as String,
    );
  }
}

class Album {
  const Album(this.id, this.title, this.artist, this.tracks);
  final int id;
  final String title;
  final String artist;
  final List<Track> tracks;
}

class Artist {
  const Artist(this.name, this.tracks);
  final String name;
  final List<Track> tracks;
}

enum LibraryStatus { loading, denied, empty, ready }

class LibraryController extends ChangeNotifier {
  static const _ch = MethodChannel('aurora/media');

  LibraryStatus status = LibraryStatus.loading;
  List<Track> tracks = const [];
  List<Album> albums = const [];
  List<Artist> artists = const [];

  Future<void> refresh() => load(silent: true);

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      status = LibraryStatus.loading;
      notifyListeners();
    }
    if (!await _permission()) {
      status = LibraryStatus.denied;
      notifyListeners();
      return;
    }
    try {
      final raw = await _ch.invokeMethod<List<dynamic>>('songs') ?? const [];
      tracks = [for (final e in raw) Track.fromMap(e as Map)];
      _index();
      status = tracks.isEmpty ? LibraryStatus.empty : LibraryStatus.ready;
    } catch (_) {
      status = LibraryStatus.empty;
    }
    notifyListeners();
  }

  Future<bool> _permission() async {
    if ((await Permission.audio.request()).isGranted) return true; // Android 13+
    return (await Permission.storage.request()).isGranted; // Android 12 и ниже
  }

  void _index() {
    final byAlbum = <int, List<Track>>{};
    final byArtist = <String, List<Track>>{};
    for (final t in tracks) {
      (byAlbum[t.albumId] ??= []).add(t);
      (byArtist[t.artist] ??= []).add(t);
    }
    int cmp(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
    albums = [
      for (final l in byAlbum.values) Album(l.first.albumId, l.first.album, l.first.artist, l)
    ]..sort((a, b) => cmp(a.title, b.title));
    artists = [for (final e in byArtist.entries) Artist(e.key, e.value)]
      ..sort((a, b) => cmp(a.name, b.name));
  }
}
