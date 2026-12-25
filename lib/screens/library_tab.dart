import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_service.dart';
import '../core/demo_data.dart';
import '../core/now_playing.dart';
import '../core/theme.dart';
import '../models/track.dart';
import '../widgets/cover.dart';
import '../widgets/track_sheet.dart';
import '../widgets/ui.dart';
import 'cari_tab.dart' show renamed;
import 'detail_screen.dart';

const _sorts = [
  ('Pertama ditambahkan', 'Pertama'), // urutan dari API: lagu yang paling awal di-scrape dulu
  ('Terbaru ditambahkan', 'Terbaru'),
  ('Judul A sampai Z', 'Judul'),
  ('Artis', 'Artis'),
  ('Paling sering diputar', 'Sering diputar'),
];

/// library.html hero: chip jenis, bar urut, baris lagu + durasi, indeks huruf di kanan.
class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key, required this.tracks, required this.onSearch});
  final List<Track> tracks;
  final VoidCallback onSearch;

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  final _sc = ScrollController();
  int _chip = 0, _sort = 0;
  Future<List<Playlist>?>? _lists; // diminta saat chip Playlist dibuka
  bool _grid = false;

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  List<Track> get _sorted {
    final l = [...widget.tracks];
    final n = nowPlaying.playCounts;
    if (_sort == 1) return l.reversed.toList();
    if (_sort == 4) l.sort((a, b) => (n[b.id] ?? 0).compareTo(n[a.id] ?? 0)); // hitungan putar di HP ini
    if (_sort == 2) l.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (_sort == 3) l.sort((a, b) => artistNames(a).toLowerCase().compareTo(artistNames(b).toLowerCase()));
    return l;
  }

  void _sortSheet() {
    final u = context.u;
    showModalBottomSheet(
      useRootNavigator: true,
      isScrollControlled: true,
      context: context,
      barrierColor: Colors.black.withValues(alpha: .45),
      backgroundColor: context.cs.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16 * u))),
      builder: (sc) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(14 * u, 8 * u, 14 * u, 20 * u),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 30 * u,
                  height: 4 * u,
                  margin: EdgeInsets.only(bottom: 10 * u),
                  decoration: BoxDecoration(
                    color: sc.cs.secondary.withValues(alpha: .5),
                    borderRadius: BorderRadius.circular(4 * u),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: 4 * u),
                child: Text(
                  'Urutkan',
                  style: AppTheme.body(11 * u, color: sc.cs.onSurface, weight: FontWeight.w600),
                ),
              ),
              for (var i = 0; i < _sorts.length; i++)
                InkWell(
                  onTap: () {
                    Navigator.pop(sc);
                    setState(() => _sort = i);
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8 * u),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(_sorts[i].$1, style: AppTheme.body(11 * u, color: sc.cs.onSurface)),
                        ),
                        if (i == _sort) ic(sc, LucideIcons.check, color: sc.cs.primary),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        statusGap(context),
        pad(context, chips(context, const ['Lagu', 'Album', 'Artis', 'Playlist'], _chip, (i) => setState(() {
          _chip = i;
          if (i == 3) _lists = ApiService().getPlaylists();
        }))),
        Expanded(child: [_songs, _albums, _artists, _playlists][_chip](context)),
      ],
    );
  }

  Widget _songs(BuildContext c) {
    final u = c.u;
    final s = c.cs;
    final list = _sorted;
    final row = 40 * u; // .tr: padding 5 + cover 30 + 5
    return Column(
      children: [
        pad(
          c,
          DefaultTextStyle(
            style: AppTheme.body(9.5 * u, color: s.secondary),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _sortSheet,
                  child: Row(
                    children: [
                      ic(c, LucideIcons.arrowDownUp, color: s.secondary),
                      SizedBox(width: 4 * u),
                      Text(_sorts[_sort].$2),
                    ],
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => nowPlaying.play(spreadShuffle(list), 0),
                  child: ic(c, LucideIcons.shuffle, color: s.secondary),
                ),
                SizedBox(width: 10 * u),
                GestureDetector(
                  onTap: () => setState(() => _grid = !_grid),
                  child: ic(c, _grid ? LucideIcons.list : LucideIcons.layoutGrid, color: s.secondary),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _grid
              ? _coverGrid(c, [for (final t in list) (t, t.title, artistNames(t), () => nowPlaying.play(list, list.indexOf(t)))])
              : ListenableBuilder(
                  listenable: nowPlaying,
                  builder: (_, _) => ListView.builder(
                    controller: _sc,
                    padding: EdgeInsets.fromLTRB(14 * u, 6 * u, 14 * u, 12 * u),
                    itemExtent: row,
                    itemCount: list.length,
                    itemBuilder: (_, i) => TrackRow(
                      track: list[i],
                      on: nowPlaying.track?.id == list[i].id,
                      trailing: durationText(c, list[i]),
                      onTap: () => nowPlaying.play(list, i),
                      onLongPress: () => showTrackSheet(c, list[i]),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  /// .g2: grid 2 kolom, jarak 10 8, judul 9.5 + keterangan.
  Widget _coverGrid(BuildContext c, List<(Track, String, String, VoidCallback)> items, {bool round = false}) {
    final u = c.u;
    final s = c.cs;
    final w = (194 - 8) / 2 * u;
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(14 * u, 6 * u, 14 * u, 12 * u),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8 * u,
        mainAxisSpacing: 10 * u,
        mainAxisExtent: w + 4 * u + 9.5 * 1.3 * u + 9.5 * 1.3 * u + 2 * u,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final (t, title, subtitle, onTap) = items[i];
        return GestureDetector(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: round ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              Cover(track: t, size: w, round: round),
              SizedBox(height: 4 * u),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(9.5 * u, color: s.onSurface, weight: FontWeight.w600),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(9.5 * u, color: s.secondary),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _albums(BuildContext c) {
    // sampul album = lagu nomor 1
    final first = <String, Track>{};
    for (final t in widget.tracks) {
      final a = t.albumTitle;
      if (a == null) continue;
      final cur = first[a];
      if (cur == null || (demoTrackNo[t.id] ?? 99) < (demoTrackNo[cur.id] ?? 99)) first[a] = t;
    }
    return _coverGrid(c, [for (final e in first.entries) (e.value, e.key, artistNames(e.value), () => openAlbum(c, e.key))]);
  }

  Widget _playlists(BuildContext c) => FutureBuilder(
        future: _lists,
        builder: (_, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final items = [
            for (final p in snap.data ?? const <Playlist>[])
              if (playlistTracks(p, widget.tracks).length case final n when n > 0) (p.head, p.head.title, '$n lagu', () => openPlaylist(c, p)),
          ];
          if (items.isNotEmpty) return _coverGrid(c, items);
          return Center(
            child: Text(snap.data == null ? 'Playlist gagal dimuat' : 'Belum ada playlist',
                style: AppTheme.body(11 * c.u, color: c.cs.secondary)),
          );
        },
      );

  Widget _artists(BuildContext c) {
    final first = <String, Track>{};
    final count = <String, int>{};
    for (final t in widget.tracks) {
      for (final a in t.artists.map((a) => a.name).toSet()) {
        first.putIfAbsent(a, () => t);
        count[a] = (count[a] ?? 0) + 1;
      }
    }
    final names = first.keys.toList();
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(14 * c.u, 6 * c.u, 14 * c.u, 12 * c.u),
      itemCount: names.length,
      itemBuilder: (_, i) => TrackRow(
        track: renamed(first[names[i]]!, names[i]),
        round: true,
        artist: names[i],
        subtitle: 'Artis · ${count[names[i]]} lagu',
        onTap: () => openArtist(c, names[i]),
      ),
    );
  }
}
