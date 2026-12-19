import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
const _letters = ['A', 'D', 'H', 'L', 'M', 'R', 'T', 'Z'];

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
  bool _grid = false;
  String? _drag; // huruf yang sedang digeser (gelembung)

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
        pad(context, chips(context, const ['Lagu', 'Album', 'Artis'], _chip, (i) => setState(() => _chip = i))),
        Expanded(child: [_songs, _albums, _artists][_chip](context)),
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
                  onTap: () => nowPlaying.play([...list]..shuffle(), 0),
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
              : Stack(
                  children: [
                    ListenableBuilder(
                      listenable: nowPlaying,
                      builder: (_, _) => ListView.builder(
                        controller: _sc,
                        padding: EdgeInsets.fromLTRB(14 * u, 6 * u, 20 * u, 12 * u),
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
                    _az(c, list, row),
                  ],
                ),
        ),
      ],
    );
  }

  /// .az: huruf 7 di kanan, huruf lagu yang diputar beraksen; geser menampilkan .bubble.
  Widget _az(BuildContext c, List<Track> list, double row) {
    final u = c.u;
    final s = c.cs;
    final cur = nowPlaying.track?.title.substring(0, 1).toUpperCase();
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (_, box) {
          void jump(double dy) {
            final l = _letters[(dy / box.maxHeight * _letters.length).floor().clamp(0, _letters.length - 1)];
            final i = list.indexWhere((t) => t.title.toUpperCase().compareTo(l) >= 0);
            if (i >= 0 && _sc.hasClients) _sc.jumpTo((i * row).clamp(0, _sc.position.maxScrollExtent));
            setState(() => _drag = l);
          }

          return Stack(
            children: [
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 16 * u,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (d) => jump(d.localPosition.dy),
                  onVerticalDragUpdate: (d) => jump(d.localPosition.dy),
                  onVerticalDragEnd: (_) => setState(() => _drag = null),
                  onTapDown: (d) => jump(d.localPosition.dy),
                  onTapUp: (_) => setState(() => _drag = null),
                  child: Padding(
                    padding: EdgeInsets.only(right: 3 * u),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final l in _letters)
                          Text(
                            l,
                            style: AppTheme.body(
                              7 * u,
                              color: l == (_drag ?? cur) ? s.primary : s.secondary,
                              weight: l == (_drag ?? cur) ? FontWeight.w700 : FontWeight.w400,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_drag != null)
                Positioned(
                  right: 22 * u,
                  top: (_letters.indexOf(_drag!) + .5) / _letters.length * box.maxHeight - 20 * u,
                  child: Container(
                    width: 40 * u,
                    height: 40 * u,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: s.primary,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(20 * u),
                        topRight: Radius.circular(20 * u),
                        bottomLeft: Radius.circular(20 * u),
                        bottomRight: Radius.circular(4 * u),
                      ),
                    ),
                    child: Text(_drag!, style: AppTheme.ttl(18 * u, color: s.surface)),
                  ),
                ),
            ],
          );
        },
      ),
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
