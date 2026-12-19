import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_service.dart';
import '../core/now_playing.dart';
import '../core/theme.dart';
import '../models/track.dart';
import '../widgets/cover.dart';
import '../widgets/track_sheet.dart';
import '../widgets/ui.dart';
import 'detail_screen.dart';
import 'jelajah_screen.dart';

/// Track tiruan untuk baris artis/album: judul diganti, sampul ikut lagu asal.
Track renamed(Track t, String title) => Track(
  id: t.id,
  title: title,
  audioUrl: '',
  coverUrl: t.coverUrl,
  coverThumb: t.coverThumb,
  duration: 0,
  artists: t.artists,
);

/// Tab Browse: kolom cari + chip di atas, rak Artis/Album/Acak sebelum mengetik,
/// cari.html "Hasil langsung saat mengetik" setelahnya. Tanpa ubin genre: data genre API belum rapi.
class CariTab extends StatefulWidget {
  const CariTab({super.key, required this.tracks});
  final List<Track> tracks;

  @override
  State<CariTab> createState() => _CariTabState();
}

class _CariTabState extends State<CariTab> {
  final _q = TextEditingController();
  final _focus = FocusNode();
  final _fieldKey = GlobalKey(); // field pindah posisi saat aktif; kunci ini menjaga koneksi keyboard
  int _chip = 0;
  // Riwayat cari, tersimpan di HP: "t:<id lagu>" atau "a:<nama artis>", terbaru di depan.
  List<String> _recent = const [];
  bool _searching = false; // /search sedang berjalan (baris "Mencari juga di lirik...")

  // Hasil /search (lirik + ejaan mirip) untuk [_apiQ]; ditambahkan di bawah hasil lokal yang instan.
  String _apiQ = '';
  List<String> _apiIds = const [];
  Timer? _debounce;

  void _searchApi() {
    final q = _query;
    _debounce?.cancel();
    _searching = q.length >= 3 && q != _apiQ; // termasuk jeda 300 ms sebelum request dikirim
    if (!_searching) return;
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final ids = await ApiService().searchIds(q);
      if (mounted && _query == q)
        setState(() {
          _apiQ = q;
          _apiIds = ids;
          _searching = false;
        });
    });
  }

  @override
  void initState() {
    super.initState();
    _q.addListener(() => setState(_searchApi));
    _focus.addListener(() => setState(() {}));
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _recent = p.getStringList('recentSearch') ?? const []);
    });
  }

  void _saveRecent(List<String> r) {
    setState(() => _recent = r);
    SharedPreferences.getInstance().then((p) => p.setStringList('recentSearch', r));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _active => _focus.hasFocus || _q.text.isNotEmpty;
  String get _query => _q.text.trim();

  void _cancel() {
    _q.clear();
    _focus.unfocus();
    setState(() => _chip = 0);
  }

  void _remember(Object o) {
    if (_query.isEmpty) return; // menjelajah tanpa kata kunci bukan pencarian
    final k = o is Track ? 't:${o.id}' : 'a:$o';
    _saveRecent([k, ..._recent.where((x) => x != k)].take(8).toList());
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final byId = {for (final t in widget.tracks) t.id: t};
    final recent = <Object>[
      for (final k in _recent)
        if (k.startsWith('a:')) k.substring(2) else if (byId[k.substring(2)] case final Track t) t,
    ];

    // Kolom cari dan chip menempel di atas; hanya isi di bawahnya yang bergulir.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        statusGap(context),
        pad(
          context,
          _field(context),
        ),
        // Chip yang sama: sebelum mengetik = jelajahi semua lagu/artis/album, saat mengetik = saring hasil.
        pad(
          context,
          chips(context, const ['Semua', 'Lagu', 'Artis', 'Album'], _chip, (i) => setState(() => _chip = i)),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (_query.isEmpty && _chip == 0)
                ..._browse(context, recent)
              else ...[
                ..._results(context),
                if (_searching && _query.length >= 3)
                  pad(
                    context,
                    Row(
                      children: [
                        SizedBox(
                          width: 12 * u,
                          height: 12 * u,
                          child: CircularProgressIndicator(strokeWidth: 1.5 * u, color: context.cs.secondary),
                        ),
                        SizedBox(width: 8 * u),
                        Text('Mencari juga di lirik...', style: AppTheme.body(10 * u, color: context.cs.secondary)),
                      ],
                    ),
                  ),
              ],
              SizedBox(height: 12 * u),
            ],
          ),
        ),
      ],
    );
  }

  /// .field: radius 10, latar s2; .on bergaris aksen 1.5 dan teks tinta.
  Widget _field(BuildContext c) {
    final u = c.u;
    final s = c.cs;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 11 * u, vertical: 7.5 * u), // di antara 5 (terlalu tipis) dan 10 (terlalu besar)
      decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(10 * u)),
      foregroundDecoration: _active
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(10 * u),
              border: Border.all(color: s.primary), // 1 dp: 1.5u kebanyakan tebal
            )
          : null,
      child: Row(
        children: [
          ic(c, LucideIcons.search, color: _active ? s.onSurface : s.secondary),
          SizedBox(width: 7 * u),
          Expanded(
            child: TextField(
              key: _fieldKey,
              controller: _q,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              cursorColor: s.primary,
              cursorWidth: 1,
              cursorHeight: 13 * u,
              style: AppTheme.body(12 * u, color: s.onSurface),
              decoration: InputDecoration.collapsed(
                hintText: 'Lagu, artis, atau sepotong lirik',
                hintStyle: AppTheme.body(12 * u, color: s.secondary),
              ),
            ),
          ),
          // Hapus teks + tutup keyboard; tanpa teks tidak ada tombol (keluar cukup dengan pindah tab/back).
          if (_q.text.isNotEmpty)
            GestureDetector(
              onTap: _cancel,
              behavior: HitTestBehavior.opaque,
              child: Padding(padding: EdgeInsets.only(left: 7 * u), child: ic(c, LucideIcons.x, color: s.secondary)),
            ),
        ],
      ),
    );
  }

  Widget _recentRow(BuildContext c, Object o) {
    final x = GestureDetector(
      onTap: () => _saveRecent([
        for (final k in _recent)
          if (k != (o is Track ? 't:${o.id}' : 'a:$o')) k,
      ]),
      child: ic(c, LucideIcons.x, color: c.cs.secondary),
    );
    if (o is Track) {
      return TrackRow(
        track: o,
        subtitle: 'Lagu · ${artistNames(o)}',
        trailing: x,
        onTap: () => nowPlaying.play([o], 0, source: 'Cari'),
      );
    }
    return _artistRow(c, o as String, 'Artis', x);
  }

  Widget _artistRow(BuildContext c, String name, String subtitle, Widget? trailing) {
    // Artis yang tersimpan bisa hilang dari daftar setelah data dimuat ulang: lewati barisnya.
    final t = widget.tracks.where((t) => t.artists.any((a) => a.name == name)).firstOrNull;
    if (t == null) return const SizedBox.shrink();
    return TrackRow(
      track: renamed(t, name),
      subtitle: subtitle,
      round: true,
      artist: name,
      query: _query,
      trailing: trailing,
      onTap: () {
        _remember(name);
        openArtist(c, name);
      },
    );
  }

  // "Acak untukmu": diacak sekali per daftar lagu, tidak berubah tiap build.
  List<Track>? _picks;

  @override
  void didUpdateWidget(CariTab old) {
    super.didUpdateWidget(old);
    if (old.tracks != widget.tracks) _picks = _hookPool = null;
  }

  // Kartu reff diambil dari lagu acak ini; liriknya dimuat (dan di-cache) saat Browse dibuka.
  List<Track>? _hookPool;

  /// Browse sebelum mengetik: Langsung ke reff, rak Artis dan Album berwarna cover, lalu Acak untukmu.
  List<Widget> _browse(BuildContext c, List<Object> recent) {
    final all = widget.tracks;
    if (all.isEmpty) return [];
    final count = <String, int>{}, face = <String, Track>{}, albums = <String, Track>{};
    for (final t in all) {
      for (final a in t.artists) {
        count[a.name] = (count[a.name] ?? 0) + 1;
        face.putIfAbsent(a.name, () => t);
      }
      if (t.albumTitle != null) albums.putIfAbsent(t.albumTitle!, () => t);
    }
    final artists = (count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!))).take(12).toList();
    final picks = _picks ??= ([...all]..shuffle()).take(8).toList();
    final pool = _hookPool ??= ([...all]..shuffle()).take(7).toList();
    return [
      if (recent.isNotEmpty) ...[
        _head(c, 'riwayat', 'Terakhir dicari', small: 'Hapus', onSmall: () => _saveRecent(const [])),
        pad(c, Column(children: [for (final o in recent) _recentRow(c, o)])),
      ],
      // Warna cover dan lirik datang belakangan: bagian ini dibangun ulang saat nowPlaying mengabarkan.
      ListenableBuilder(listenable: nowPlaying, builder: (_, _) => _hooks(c, pool)),
      _head(c, 'paling banyak lagunya', 'Artis', small: 'Lihat semua', onSmall: () => setState(() => _chip = 2)),
      ListenableBuilder(listenable: nowPlaying, builder: (_, _) => _artistShelf(c, artists, face, count)),
      _head(c, 'baru masuk', 'Album', small: 'Lihat semua', onSmall: () => setState(() => _chip = 3)),
      _albumShelf(c, albums.entries.take(12).toList()),
      _head(
        c,
        'pilihan acak',
        'Acak untukmu',
        small: 'Jelajahi',
        onSmall: () => Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) => JelajahScreen(title: 'Acak untukmu', tracks: all),
          ),
        ),
      ),
      pad(
        c,
        Column(
          children: [
            for (var i = 0; i < picks.length; i++)
              TrackRow(
                track: picks[i],
                trailing: GestureDetector(
                  onTap: () => showTrackSheet(c, picks[i]),
                  child: ic(c, LucideIcons.ellipsis, color: c.cs.secondary),
                ),
                onLongPress: () => showTrackSheet(c, picks[i]),
                onTap: () => nowPlaying.play(picks, i, source: 'Acak untukmu'),
              ),
          ],
        ),
      ),
    ];
  }

  /// Judul bagian: label kecil huruf kecil berjarak lebar (.brand di web Lament) di atas judul.
  Widget _head(BuildContext c, String eyebrow, String title, {String? small, VoidCallback? onSmall}) {
    final u = c.u;
    return pad(
      c,
      top: 12,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: AppTheme.body(
              8 * u,
              color: c.cs.secondary,
              weight: FontWeight.w300,
            ).copyWith(letterSpacing: 8 * u * .15),
          ),
          sub(c, title, small: small, onSmall: onSmall, size: 14),
        ],
      ),
    );
  }

  Widget _hlist(BuildContext c, double h, int n, Widget Function(int) item) {
    final u = c.u;
    return SizedBox(
      height: h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 14 * u, vertical: 6 * u),
        itemCount: n,
        separatorBuilder: (_, _) => SizedBox(width: 8 * u),
        itemBuilder: (_, i) => item(i),
      ),
    );
  }

  /// "Langsung ke reff": baris yang paling sering diulang di lagu itu ([hookOf]), di kartu warna cover.
  /// Tap = putar lagu mulai dari baris tersebut. Lagu tanpa lirik bertimestamp dilewati.
  Widget _hooks(BuildContext c, List<Track> pool) {
    final u = c.u;
    final b = Theme.of(c).brightness;
    final ready = <(Track, Lyric)>[];
    for (final t in pool) {
      final l = lyricsOf(t);
      final h = l == null ? null : hookOf(l);
      if (h != null) ready.add((t, h));
    }
    if (ready.isEmpty) return const SizedBox.shrink();
    final tracks = [for (final r in ready) r.$1];
    final white = Colors.white.withValues(alpha: .75);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(c, 'dari sepotong lirik', 'Langsung ke reff'),
        _hlist(c, 132 * u, ready.length, (i) {
          final (t, h) = ready[i];
          final k = tintOf(t, b, onReady: nowPlaying.changed);
          return GestureDetector(
            onTap: () => nowPlaying.play(
              tracks,
              i,
              source: 'kartu reff',
              at: Duration(milliseconds: h.t),
            ),
            child: Container(
              width: 150 * u,
              padding: EdgeInsets.all(10 * u),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14 * u),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color.lerp(k, Colors.black, .1)!, Color.lerp(k, Colors.black, .62)!],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ic(c, LucideIcons.quote, color: white, size: 12),
                  SizedBox(height: 4 * u),
                  Expanded(
                    child: Text(
                      h.text.trim(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.ttl(12.5 * u, color: Colors.white),
                    ),
                  ),
                  Row(
                    children: [
                      Cover(track: t, size: 22 * u, radius: 5),
                      SizedBox(width: 6 * u),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.body(8.5 * u, color: Colors.white, weight: FontWeight.w600),
                            ),
                            Text(
                              artistNames(t),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.body(8 * u, color: white),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 6 * u),
                      Container(
                        width: 22 * u,
                        height: 22 * u,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: Icon(LucideIcons.play, size: 10 * u, color: Colors.black),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  /// Artis: foto bulat bercincin warna cover, nama, jumlah lagu.
  Widget _artistShelf(BuildContext c, List<String> artists, Map<String, Track> face, Map<String, int> count) {
    final u = c.u;
    final b = Theme.of(c).brightness;
    final w = 56 * u;
    return _hlist(c, w + 8 * u + 9 * 1.3 * u + 8 * 1.3 * u + 14 * u, artists.length, (i) {
      final a = artists[i];
      return GestureDetector(
        onTap: () => openArtist(c, a),
        child: SizedBox(
          width: w + 4 * u,
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.all(2 * u),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: tintOf(face[a]!, b, onReady: nowPlaying.changed),
                    width: 1.5 * u,
                  ),
                ),
                child: Cover(track: face[a]!, size: w - 3 * u, round: true, artist: a),
              ),
              SizedBox(height: 4 * u),
              Text(
                a,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(9 * u, color: c.cs.onSurface, weight: FontWeight.w600),
              ),
              Text('${count[a]} lagu', style: AppTheme.body(8 * u, color: c.cs.secondary)),
            ],
          ),
        ),
      );
    });
  }

  /// Album: cover polos sedikit lebih lebar dari rak artis, judul + artis di bawahnya.
  Widget _albumShelf(BuildContext c, List<MapEntry<String, Track>> albums) {
    final u = c.u;
    final w = 84 * u;
    return _hlist(c, w + 4 * u + 9 * 1.3 * u + 8 * 1.3 * u + 14 * u, albums.length, (i) {
      final (al, t) = (albums[i].key, albums[i].value);
      return GestureDetector(
        onTap: () => openAlbum(c, al),
        child: SizedBox(
          width: w,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Cover(track: t, size: w),
            SizedBox(height: 4 * u),
            Text(al,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(9 * u, color: c.cs.onSurface, weight: FontWeight.w600)),
            Text(artistNames(t),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.body(8 * u, color: c.cs.secondary)),
          ]),
        ),
      );
    });
  }

  List<Widget> _results(BuildContext c) {
    final u = c.u;
    final s = c.cs;
    final q = _query.toLowerCase(); // kosong = chip Lagu/Artis/Album tanpa kata kunci: tampilkan semua
    bool has(String x) => x.toLowerCase().contains(q);
    final all = widget.tracks;
    // Tiap kata cukup ada di judul, artis, atau album: "saturn sza" menemukan Saturn oleh SZA.
    final words = q.split(' ').where((w) => w.isNotEmpty);
    final songs = all.where((t) {
      final hay = '${t.title} ${t.artists.map((a) => a.name).join(' ')} ${t.albumTitle ?? ''}'.toLowerCase();
      return words.every(hay.contains);
    }).toList();
    if (_apiQ == _query && _apiIds.isNotEmpty) {
      final byId = {for (final t in all) t.id: t};
      final local = {for (final t in songs) t.id};
      songs.addAll([
        for (final id in _apiIds)
          if (!local.contains(id) && byId[id] != null) byId[id]!,
      ]);
    }
    final artists = {
      for (final t in all)
        for (final a in t.artists)
          if (has(a.name)) a.name,
    }.toList();
    List<Track> byArtist(String a) => all.where((t) => t.artists.any((x) => x.name == a)).toList();
    if (q.isEmpty) artists.sort((a, b) => byArtist(b).length.compareTo(byArtist(a).length));
    final albums = {
      for (final t in all)
        if (t.albumTitle != null && has(t.albumTitle!)) t.albumTitle!,
    }.toList();

    // "Tidak ada hasil" baru setelah /search (lirik) juga selesai; selama itu cukup baris "Mencari juga di lirik...".
    if (songs.isEmpty && artists.isEmpty && albums.isEmpty && _searching) return [];
    if (songs.isEmpty && artists.isEmpty && albums.isEmpty) {
      final words = _query.split(RegExp(r'\s+'));
      final shorter = words.length > 1 ? words.sublist(0, words.length - 1).join(' ') : null;
      return [
        Padding(
          padding: EdgeInsets.fromLTRB(22 * u, 60 * u, 22 * u, 0),
          child: Column(
            children: [
              Text(
                'Tidak ada hasil untuk "$_query"',
                textAlign: TextAlign.center,
                style: AppTheme.ttl(14 * u, color: s.onSurface),
              ),
              SizedBox(height: 6 * u),
              Text(
                'Coba kata yang lebih pendek atau cek ejaannya.',
                textAlign: TextAlign.center,
                style: AppTheme.body(10 * u, color: s.secondary),
              ),
              if (shorter != null) ...[
                SizedBox(height: 12 * u),
                pill(
                  c,
                  'Cari "$shorter"',
                  onTap: () {
                    _q.text = shorter;
                    _q.selection = TextSelection.collapsed(offset: shorter.length);
                  },
                ),
              ],
            ],
          ),
        ),
      ];
    }

    Widget songRow(Track t, {bool detail = false}) => TrackRow(
      track: t,
      query: _query,
      subtitle: detail && t.albumTitle != null ? '${artistNames(t)} · ${t.albumTitle}' : null,
      trailing: detail
          ? durationText(c, t)
          : GestureDetector(
              onTap: () => showTrackSheet(c, t),
              child: ic(c, LucideIcons.ellipsis, color: s.secondary),
            ),
      onLongPress: () => showTrackSheet(c, t),
      onTap: () {
        _remember(t);
        nowPlaying.play(songs, songs.indexOf(t), source: 'Cari');
      },
    );

    // Tiap baris jadi anak ListView sendiri (bukan satu Column): hanya yang terlihat yang dibangun,
    // jadi ratusan hasil tidak memperlambat tiap ketikan.
    List<Widget> rows(Iterable<Widget> r) {
      final l = r.toList();
      return [for (var i = 0; i < l.length; i++) pad(c, l[i], top: i == 0 ? 6 : 0, bottom: i == l.length - 1 ? 6 : 0)];
    }

    switch (_chip) {
      case 1:
        return rows([for (final t in songs) songRow(t, detail: true)]);
      case 2:
        return rows([for (final a in artists) _artistRow(c, a, 'Artis · ${byArtist(a).length} lagu', null)]);
      case 3:
        return rows([
          for (final al in albums)
            () {
              final first = all.firstWhere((t) => t.albumTitle == al);
              return TrackRow(
                track: renamed(first, al),
                query: _query,
                subtitle: 'Album · ${artistNames(first)}',
                onTap: () => openAlbum(c, al),
              );
            }(),
        ]);
    }

    // Semua: hasil teratas (artis bila cocok, selain itu lagu), lalu Lagu.
    final topArtist = artists.isNotEmpty ? artists.first : null;
    final topList = topArtist != null ? byArtist(topArtist) : songs;
    return [
      pad(
        c,
        GestureDetector(
          onTap: () {
            if (topArtist == null) return nowPlaying.play(songs, 0, source: 'Cari');
            _remember(topArtist);
            openArtist(c, topArtist);
          },
          child: Container(
            padding: EdgeInsets.all(10 * u),
            decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(12 * u)),
            child: Row(
              children: [
                Cover(track: topList.first, size: 52 * u, round: topArtist != null, artist: topArtist),
                SizedBox(width: 10 * u),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hasil teratas', style: AppTheme.body(9 * u, color: s.secondary)),
                      hitText(
                        topArtist ?? topList.first.title,
                        _query,
                        AppTheme.ttl(15 * u, color: s.onSurface),
                        s.primary,
                      ),
                      Text(
                        topArtist != null ? 'Artis · ${topList.length} lagu' : 'Lagu · ${artistNames(topList.first)}',
                        style: AppTheme.body(9.5 * u, color: s.secondary),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 10 * u),
                big(c, size: 34, onTap: () => nowPlaying.play(topList, 0, source: topArtist ?? 'Cari')),
              ],
            ),
          ),
        ),
      ),
      if (songs.isNotEmpty) ...[
        pad(c, sub(c, 'Lagu')),
        pad(c, Column(children: [for (final t in songs.take(6)) songRow(t)])),
      ],
    ];
  }
}
