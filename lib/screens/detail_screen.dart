import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/demo_data.dart';
import '../core/now_playing.dart';
import '../core/theme.dart';
import '../models/track.dart';
import '../widgets/cover.dart';
import '../core/panel.dart';
import '../widgets/track_sheet.dart';
import '../widgets/ui.dart';

void openAlbum(BuildContext c, String album) => _open(DetailScreen(
    name: album,
    tracks: nowPlaying.library.where((t) => t.albumTitle == album).toList()
      ..sort((a, b) => (demoTrackNo[a.id] ?? 99).compareTo(demoTrackNo[b.id] ?? 99))));

void openArtist(BuildContext c, String artist) => _open(DetailScreen(
    name: artist, artist: true, tracks: nowPlaying.library.where((t) => t.artists.any((a) => a.name == artist)).toList()));

/// Lagu playlist sesuai urutan di admin; lagu yang belum ada di HP dilewati.
List<Track> playlistTracks(Playlist p, List<Track> library) {
  final byId = {for (final t in library) t.id: t};
  return [for (final id in p.ids) ?byId[id]];
}

void openPlaylist(BuildContext c, Playlist p) =>
    _open(DetailScreen(name: p.head.title, playlist: p.head, tracks: playlistTracks(p, nowPlaying.library)));

/// Album dan artis memakai warna cover lagu pertamanya (cover biru = halaman biru), seperti player.
void _open(DetailScreen d) =>
    pushInner(d.tracks.isEmpty ? d : TrackTheme(tint: true, of: d.playlist ?? d.tracks.first, child: d));

/// detail.html: "Header album yang menyusut" dan "Halaman artis".
class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.name, required this.tracks, this.artist = false, this.playlist});
  final String name;
  final List<Track> tracks;
  final bool artist;

  /// Sampul playlist; null = halaman album atau artis.
  final Track? playlist;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  final _sc = ScrollController();
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _sc.addListener(() {
      final c = _sc.offset > 200 * context.u;
      if (c != _collapsed) setState(() => _collapsed = c);
    });
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  void _play(int i) => nowPlaying.play(widget.tracks, i, source: widget.name);

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    final t = widget.tracks;
    if (t.isEmpty) return const Scaffold();
    final accent = s.primary; // warna cover dari TrackTheme di _open

    Widget trn(int i) => InkWell(
          onTap: () => _play(i),
          onLongPress: () => showTrackSheet(context, t[i]),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 6 * u),
            child: ListenableBuilder(
              listenable: nowPlaying,
              builder: (_, _) {
                final on = nowPlaying.track?.id == t[i].id;
                return Row(children: [
                  SizedBox(
                      width: 14 * u,
                      child: Text('${i + 1}', textAlign: TextAlign.center, style: AppTheme.body(9.5 * u, color: s.secondary))),
                  SizedBox(width: 10 * u),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t[i].title, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppTheme.body(11 * u, color: on ? s.primary : s.onSurface, weight: FontWeight.w600)),
                      Text(artistNames(t[i]), maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppTheme.body(9.5 * u, color: s.secondary)),
                    ]),
                  ),
                  SizedBox(width: 10 * u),
                  GestureDetector(
                      onTap: () => showTrackSheet(context, t[i]), child: ic(context, LucideIcons.ellipsisVertical, color: s.secondary)),
                ]);
              },
            ),
          ),
        );

    Widget acts(IconData? first) => pad(
          context,
          Row(children: [
            if (first != null) ...[ghost(context, first), SizedBox(width: 12 * u)],
            ListenableBuilder(
              listenable: nowPlaying,
              builder: (_, _) => ghost(context, LucideIcons.shuffle, on: nowPlaying.shuffle, onTap: nowPlaying.toggleShuffle),
            ),
            const Spacer(),
            big(context, size: 40, onTap: () => _play(0)),
          ]),
        );

    final header = widget.artist
        ? [
            SizedBox(
              height: 228 * u,
              child: Stack(fit: StackFit.expand, children: [
                Cover(track: t.first, size: double.infinity, radius: 0, artist: widget.name),
                DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [.4, .92],
                            colors: [s.surface.withValues(alpha: 0), s.surface]))),
                Positioned(
                  left: 14 * u,
                  bottom: 10 * u,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ttl(context, widget.name, size: 22),
                    Text('${t.length} lagu di Lament',
                        style: AppTheme.body(9.5 * u, color: s.onSurface.withValues(alpha: .75))),
                  ]),
                ),
              ]),
            ),
            acts(null), // tanpa tombol ikuti: Lament tidak punya akun
            pad(context, sub(context, 'Populer')),
          ]
        : [
            statusGap(context),
            backRow(context,
                right: GestureDetector(
                    onTap: () => showListSheet(context, widget.name, t), child: ic(context, LucideIcons.ellipsis))),
            pad(
              context,
              Center(
                child: Padding(
                  padding: EdgeInsets.only(top: 4 * u, bottom: 10 * u),
                  child: Cover(
                    track: widget.playlist ?? t.first,
                    size: 194 * .62 * u,
                    shadow: [BoxShadow(color: Colors.black.withValues(alpha: .6), offset: Offset(0, 14 * u), blurRadius: 30 * u, spreadRadius: -12 * u)],
                  ),
                ),
              ),
            ),
            pad(
              context,
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ttl(context, widget.name, size: 16),
                SizedBox(height: 2 * u),
                Text(widget.playlist != null ? 'Playlist · ${t.length} lagu' : '${artistNames(t.first)} · Album · ${t.length} lagu', style: AppTheme.body(10 * u, color: s.secondary)),
              ]),
            ),
            acts(null), // tanpa tombol suka: Lament tidak punya akun
          ];

    return Scaffold(
      body: Stack(children: [
        Container(
          decoration: widget.artist
              ? null
              : BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, .62],
                      colors: [Color.lerp(s.surface, accent, .45)!, s.surface])),
          child: ListView(controller: _sc, padding: EdgeInsets.zero, children: [
            ...header,
            pad(context, Column(children: [for (var i = 0; i < t.length; i++) trn(i)])),
          ]),
        ),
        // Setelah scroll: app bar + tombol putar kecil.
        if (_collapsed)
          Container(
            color: Color.lerp(s.surface, accent, .3),
            padding: EdgeInsets.fromLTRB(14 * u, 0, 14 * u, 8 * u),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              statusGap(context),
              Padding(
                padding: EdgeInsets.only(top: 6 * u),
                child: Row(children: [
                  GestureDetector(onTap: () => Navigator.pop(context), child: ic(context, LucideIcons.chevronLeft)),
                  SizedBox(width: 10 * u),
                  Expanded(
                      child: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppTheme.body(11 * u, color: s.onSurface, weight: FontWeight.w600))),
                  SizedBox(width: 10 * u),
                  big(context, size: 28, onTap: () => _play(0)),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}
