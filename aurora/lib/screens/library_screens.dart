import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../data.dart';
import '../player.dart';
import '../theme.dart';
import '../ui.dart';

/// Страница с большим заголовком, который сворачивается при прокрутке, как в iOS.
class LargeTitleScaffold extends StatelessWidget {
  const LargeTitleScaffold(
      {super.key, required this.title, required this.slivers, this.backLabel, this.onRefresh});

  final String title;
  final List<Widget> slivers;
  final String? backLabel;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: C.bg,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(title),
            previousPageTitle: backLabel,
            backgroundColor: C.bg,
            border: null,
          ),
          if (onRefresh != null) CupertinoSliverRefreshControl(onRefresh: onRefresh),
          ...slivers,
          // место под плавающие мини-плеер и навигацию
          SliverToBoxAdapter(
              child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 180)),
        ],
      ),
    );
  }
}

List<Widget> gate(LibraryController lib, List<Widget> Function() ready) {
  Widget fill(Widget w) => SliverFillRemaining(hasScrollBody: false, child: w);
  switch (lib.status) {
    case LibraryStatus.loading:
      return [fill(const Center(child: CupertinoActivityIndicator(radius: 14)))];
    case LibraryStatus.denied:
      return [
        fill(StateView(
          icon: CupertinoIcons.lock_fill,
          title: 'Нет доступа к\u00A0музыке',
          text: 'Разрешите доступ к\u00A0аудиофайлам, чтобы плеер показал вашу медиатеку.',
          actionLabel: 'Открыть настройки',
          onAction: openAppSettings,
        ))
      ];
    case LibraryStatus.empty:
      return [
        fill(const StateView(
          icon: CupertinoIcons.music_albums,
          title: 'Музыки пока нет',
          text: 'Добавьте файлы в\u00A0память телефона\u00A0— они появятся здесь.',
        ))
      ];
    case LibraryStatus.ready:
      return ready();
  }
}

class TrackSliver extends StatelessWidget {
  const TrackSliver({super.key, required this.tracks});
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    final pc = context.read<PlayerController>();
    return SliverFixedExtentList(
      itemExtent: 68,
      delegate: SliverChildBuilderDelegate(
        (_, i) => TrackTile(track: tracks[i], onTap: () => pc.play(tracks, i)),
        childCount: tracks.length,
      ),
    );
  }
}

class SongsScreen extends StatelessWidget {
  const SongsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryController>();
    return LargeTitleScaffold(
      title: 'Песни',
      onRefresh: lib.refresh,
      slivers: gate(lib, () => [
            SliverToBoxAdapter(child: PlayShuffleRow(tracks: lib.tracks)),
            TrackSliver(tracks: lib.tracks),
          ]),
    );
  }
}

class AlbumsScreen extends StatelessWidget {
  const AlbumsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryController>();
    return LargeTitleScaffold(
      title: 'Альбомы',
      slivers: gate(lib, () => [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 20,
                  crossAxisSpacing: 16,
                  childAspectRatio: 0.74,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _AlbumCard(album: lib.albums[i]),
                  childCount: lib.albums.length,
                ),
              ),
            ),
          ]),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album});
  final Album album;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: '${album.title}, ${album.artist}',
      pressedColor: C.surface,
      radius: 20,
      onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(
        builder: (_) => TrackListPage(
          title: album.title,
          subtitle: '${album.artist} · ${plural(album.tracks.length, 'песня', 'песни', 'песен')}',
          tracks: album.tracks,
          backLabel: 'Альбомы',
        ),
      )),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Artwork(album.tracks.first, radius: 20, px: 400),
          ),
          const SizedBox(height: 8),
          Text(album.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.title.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
          Text(album.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sub),
        ],
      ),
    );
  }
}

class ArtistsScreen extends StatelessWidget {
  const ArtistsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryController>();
    return LargeTitleScaffold(
      title: 'Исполнители',
      slivers: gate(lib, () => [
            SliverFixedExtentList(
              itemExtent: 68,
              delegate: SliverChildBuilderDelegate(
                (_, i) => _ArtistRow(artist: lib.artists[i]),
                childCount: lib.artists.length,
              ),
            ),
          ]),
    );
  }
}

class _ArtistRow extends StatelessWidget {
  const _ArtistRow({required this.artist});
  final Artist artist;

  @override
  Widget build(BuildContext context) {
    final count = plural(artist.tracks.length, 'песня', 'песни', 'песен');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Tappable(
        label: '${artist.name}, $count',
        radius: 18,
        onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(
          builder: (_) => TrackListPage(
            title: artist.name,
            subtitle: count,
            tracks: artist.tracks,
            backLabel: 'Исполнители',
            round: true,
          ),
        )),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Artwork(artist.tracks.first, size: 52, radius: 26, px: 140),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(artist.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title),
                    const SizedBox(height: 3),
                    Text(count, style: T.sub),
                  ],
                ),
              ),
              const Icon(CupertinoIcons.chevron_right, size: 15, color: C.dim),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}

/// Детальная страница альбома или исполнителя.
class TrackListPage extends StatelessWidget {
  const TrackListPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tracks,
    required this.backLabel,
    this.round = false,
  });

  final String title;
  final String subtitle;
  final List<Track> tracks;
  final String backLabel;
  final bool round;

  @override
  Widget build(BuildContext context) {
    return LargeTitleScaffold(
      title: title,
      backLabel: backLabel,
      slivers: [
        SliverToBoxAdapter(
          child: LayoutBuilder(builder: (_, box) {
            final s = math.min(box.maxWidth * 0.6, 260.0);
            return Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Column(
                children: [
                  DominantColor(
                    track: tracks.first,
                    builder: (_, c) => Artwork(tracks.first,
                        size: s, radius: round ? s / 2 : 22, px: 600, glow: c),
                  ),
                  const SizedBox(height: 22),
                  Text(subtitle, style: T.sub),
                ],
              ),
            );
          }),
        ),
        SliverToBoxAdapter(child: PlayShuffleRow(tracks: tracks)),
        TrackSliver(tracks: tracks),
      ],
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryController>();
    final q = _q.trim().toLowerCase();
    final found = q.isEmpty
        ? const <Track>[]
        : lib.tracks
            .where((t) =>
                t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q) ||
                t.album.toLowerCase().contains(q))
            .toList();

    return LargeTitleScaffold(
      title: 'Поиск',
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: CupertinoSearchTextField(
              placeholder: 'Песни, альбомы, исполнители',
              backgroundColor: C.surface2,
              borderRadius: BorderRadius.circular(16),
              style: const TextStyle(color: C.text, fontSize: 17),
              placeholderStyle: const TextStyle(color: C.dim, fontSize: 17),
              itemColor: C.dim,
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
        ),
        if (q.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: 80),
              child: StateView(
                icon: CupertinoIcons.search,
                title: 'Найдите свою музыку',
                text: 'Начните вводить название песни, альбома или\u00A0исполнителя.',
              ),
            ),
          )
        else if (found.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: 80),
              child: StateView(
                icon: CupertinoIcons.search,
                title: 'Ничего не\u00A0найдено',
                text: 'Проверьте запрос и\u00A0попробуйте ещё\u00A0раз.',
              ),
            ),
          )
        else
          TrackSliver(tracks: found),
      ],
    );
  }
}
