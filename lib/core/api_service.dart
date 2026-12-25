import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' show max;

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track.dart';
import 'config.dart';
import 'demo_data.dart';
import 'now_playing.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String get _baseUrl => apiUrl.endsWith('/') ? apiUrl.substring(0, apiUrl.length - 1) : apiUrl;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (apiKey.isNotEmpty) ...{'Authorization': 'Bearer $apiKey', 'x-api-key': apiKey},
  };

  /// Proxy web mengirim bentuk web (audioUrl, album: String, images[]), lament-api langsung mengirim
  /// bentuk mentah (audio_url, album: {title}, cover_url). Samakan ke bentuk mentah untuk Track.fromJson.
  /// Hanya field yang dipakai app: cache di HP jadi kecil dan cepat dibaca. Aman dipanggil ulang
  /// pada hasilnya sendiri (cache tersimpan sudah dalam bentuk ini).
  static Map<String, dynamic> _normalize(Map<String, dynamic> d) {
    // API: large 640, medium 300, small 64, lalu file asli TANPA width. File asli jangan jadi thumbnail.
    final all = [for (final i in (d['images'] as List? ?? const [])) Map<String, dynamic>.from(i as Map)];
    final sized = all.where((i) => i['width'] != null).toList()
      ..sort((a, b) => (b['width'] as num).compareTo(a['width'] as num));
    final images = sized.isEmpty ? all : sized; // cover luar CDN: satu gambar tanpa ukuran
    final album = d['album'] ?? (d['album_title'] == null ? null : {'title': d['album_title']});
    return {
      'id': d['id'],
      'title': d['title'],
      'artists': d['artists'],
      'audio_url': d['audio_url'] ?? d['audioUrl'] ?? '',
      'cover_url': _extractRealUrl((d['cover_url'] ?? (images.isEmpty ? null : images.first['url']))?.toString()),
      'cover_thumb': _extractRealUrl((d['cover_thumb'] ?? (images.isEmpty ? null : images.last['url']))?.toString()),
      'album': album is String ? {'title': album} : album,
      'duration': (d['duration'] as num?)?.round() ?? 0,
      'loudness': d['loudness'],
    };
  }

  static String _extractRealUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    if (url.contains('/images/i/')) {
      try {
        final parts = url.split('/images/i/');
        if (parts.length > 1) {
          final base64Str = parts[1];
          // Fix padding if needed
          String normalized = base64Str.replaceAll('-', '+').replaceAll('_', '/');
          while (normalized.length % 4 != 0) {
            normalized += '=';
          }
          final decoded = utf8.decode(base64.decode(normalized));
          return decoded;
        }
      } catch (e) {
        print('Error decoding image url: $e');
      }
    }
    return url;
  }

  static const _versionKey = 'tracks_version', _checkedKey = 'tracks_checked_at';

  /// Versi katalog dari lament-api (/sync/version, tanpa kunci, ringan). Berubah tiap ada lagu baru/diubah.
  Future<int?> _catalogVersion() async {
    try {
      final r = await http.get(Uri.parse('$_baseUrl/sync/version')).timeout(const Duration(seconds: 20));
      offline = false;
      if (r.statusCode == 200) return (json.decode(r.body)['version'] as num?)?.toInt();
    } catch (e) {
      offline = true;
      print('Error fetching catalog version: $e');
    }
    return null;
  }

  /// Cara Spotify: daftar tersimpan dipakai dulu, daftar penuh hanya diunduh ulang bila versi katalog
  /// berubah, dan versinya sendiri paling sering dicek tiap 30 menit. Hemat kuota Worker Cloudflare:
  /// buka app berkali-kali = 0 permintaan; katalog tidak berubah = 1 permintaan kecil.
  /// [force] (tarik untuk segarkan, Coba lagi) melewati jeda 30 menit.
  Future<List<Track>> getTracks({bool force = false}) async {
    offline = false;
    final p = await SharedPreferences.getInstance();
    // Sisa versi lama: cache 100 lagu mentah dan lirik (pindah ke SharedPreferencesAsync, lihat getLyrics).
    for (final k in p.getKeys().where((k) => k == 'tracks_cache' || k == 'tracks_cache_v3' || k == 'tracks_cache_v4' || k.startsWith('lyr_')).toList()) {
      p.remove(k);
    }
    final saved = p.getString(_cacheKey);
    _loadPhotos(p);
    final now = DateTime.now().millisecondsSinceEpoch;
    int? version;
    if (saved != null) {
      if (!force && now - (p.getInt(_checkedKey) ?? 0) < const Duration(minutes: 30).inMilliseconds) {
        return _parseAsync(saved);
      }
      version = await _catalogVersion();
      if (version == null) {
        offline = true; // jaringan/backend tidak terjangkau: tetap tampilkan yang tersimpan
        return _parseAsync(saved);
      }
      if (version == p.getInt(_versionKey)) {
        p.setInt(_checkedKey, now);
        return _parseAsync(saved);
      }
      // Katalog berubah (lagu baru/diubah, atau lirik disinkron ulang lalu Purge Cache): lirik tersimpan dibuang
      // dan diunduh lagi saat lagunya diputar. Dulu disimpan selamanya, jadi perbaikan lirik tidak sampai ke HP.
      _lyrics.clear();
      final a = SharedPreferencesAsync();
      final old = (await a.getKeys()).where((k) => k.startsWith('lyr2_') || k.startsWith('lyr3_')).toSet();
      if (old.isNotEmpty) await a.clear(allowList: old);
    }
    try {
      // Semua lagu, 100 per halaman (batas API). sort=newest = urutan polos, jadi offset tidak melompat
      // (urutan bawaan mencampur 2x kandidat per halaman). Hanya terjadi saat versi katalog berubah.
      // 5 halaman sekaligus (paralel): di jaringan HP yang lambat, waktunya ~1 kali jeda, bukan 5 kali.
      Future<List> page(int offset) async {
        final r = await http
            .get(Uri.parse('$_baseUrl/tracks?sort=oldest&limit=100&offset=$offset'), headers: _headers)
            .timeout(const Duration(seconds: 40));
        if (r.statusCode != 200) {
          throw 'HTTP ${r.statusCode}${r.statusCode == 401 ? ' (LAMENT_API_KEY kosong/salah)' : ''}';
        }
        return json.decode(r.body) as List;
      }

      // Versi katalog diminta bersamaan dengan lagu (bisa beberapa detik di Worker), bukan sesudahnya.
      final versionLater = version == null ? _catalogVersion() : null;
      final pages = <dynamic>[];
      for (var offset = 0; ; offset += 500) {
        final batch = await Future.wait([for (var o = offset; o < offset + 500; o += 100) page(o)]);
        for (final b in batch) {
          pages.addAll(b);
        }
        if (batch.last.length < 100) break;
      }
      // Disimpan dalam bentuk ringkas (tanpa images[] dst.): kecil di HP, cepat dibaca saat app dibuka.
      final body = await _encodeAsync(pages);
      final tracks = await _parseAsync(body);
      p.setString(_cacheKey, body);
      _fetchPhotos(p); // katalog berubah: artis baru / foto baru ikut diunduh
      p.setInt(_checkedKey, now);
      // Daftar lagu tidak menunggu versi: versi disimpan begitu datang.
      if (version != null) {
        p.setInt(_versionKey, version);
      } else {
        versionLater?.then((v) {
          if (v != null) p.setInt(_versionKey, v);
        });
      }
      return tracks;
    } catch (e) {
      print('Error fetching tracks: $e');
    }

    // kondisi.html "offline": data terakhir yang tersimpan tetap tampil.
    if (saved != null) {
      offline = true;
      return _parseAsync(saved);
    }

    // API tidak terjangkau: pakai data contoh dari mockup referensi.
    offline = true;
    return demoTracks;
  }

  static const _cacheKey = 'tracks_cache_v5'; // v5: ada loudness (v4 tanpa, jadi diunduh ulang sekali)
  static const _photosKey = 'artist_photos_v1';

  void _loadPhotos(SharedPreferences p) {
    final s = p.getString(_photosKey);
    // Foto artis bisa diperbaiki tanpa versi katalog berubah: segarkan paling lama sehari sekali.
    final age = DateTime.now().millisecondsSinceEpoch - (p.getInt('${_photosKey}_at') ?? 0);
    if (s == null || age > const Duration(days: 1).inMilliseconds) _fetchPhotos(p);
    if (s == null) return;
    artistPhotos.value = {
      for (final e in (json.decode(s) as Map).entries) e.key as String: List<String>.from(e.value as List),
    };
  }

  /// Semua artis dari /artists (100 per halaman): nama -> URL foto kecil, sedang, besar.
  Future<void> _fetchPhotos(SharedPreferences p) async {
    try {
      final all = <String, List<String>>{};
      for (var o = 0; ; o += 100) {
        final r = await http
            .get(Uri.parse('$_baseUrl/artists?limit=100&offset=$o'), headers: _headers)
            .timeout(const Duration(seconds: 30));
        if (r.statusCode != 200) return;
        final l = json.decode(r.body) as List;
        for (final a in l) {
          final sized = [
            for (final i in (a['images'] as List? ?? const []))
              if (i['width'] != null) i,
          ]..sort((x, y) => (x['width'] as num).compareTo(y['width'] as num));
          if (sized.isNotEmpty) all[a['name'] as String] = [for (final i in sized) i['url'] as String];
        }
        if (l.length < 100) break;
      }
      artistPhotos.value = all;
      p.setString(_photosKey, json.encode(all));
      p.setInt('${_photosKey}_at', DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      print('Error fetching artist photos: $e');
    }
  }

  /// Static: closure di dalam getTracks ikut membawa konteks fungsinya (Future, `this`) yang tidak
  /// bisa dikirim ke isolate. Di sini closure hanya membawa [pages].
  static Future<String> _encodeAsync(List pages) => Isolate.run(
        () => json.encode([for (final d in pages) _normalize(Map<String, dynamic>.from(d as Map))]),
      );

  static List<Track> _parse(String body) => [
    for (final d in json.decode(body) as List) Track.fromJson(_normalize(Map<String, dynamic>.from(d as Map))),
  ];

  // Teks yang sama tidak di-parse dua kali (cachedTracks lalu getTracks saat app dibuka).
  String? _lastBody;
  Future<List<Track>>? _lastTracks;

  /// Parse di isolate lain: ratusan lagu tidak membuat animasi pembuka tersendat.
  Future<List<Track>> _parseAsync(String body) {
    if (body == _lastBody) return _lastTracks!;
    _lastBody = body;
    return _lastTracks = Isolate.run(() => _parse(body));
  }

  /// Daftar lagu dari pembukaan terakhir, supaya app langsung tampil sebelum backend menjawab.
  Future<List<Track>?> cachedTracks() async {
    final body = (await SharedPreferences.getInstance()).getString(_cacheKey);
    if (body == null) return null;
    try {
      return await _parseAsync(body);
    } catch (_) {
      return null;
    }
  }

  List<Playlist>? _playlists;

  /// Playlist dari admin. Hanya sampul, judul, dan id lagu; datanya sudah ada di HP. Diunduh sekali per app
  /// dibuka dan disimpan, jadi tetap tampil saat offline. null = gagal dan belum pernah tersimpan.
  Future<List<Playlist>?> getPlaylists() async {
    if (_playlists != null) return _playlists;
    const key = 'playlists_v1';
    final p = await SharedPreferences.getInstance();
    try {
      Future<dynamic> get(String path) async {
        final r = await http.get(Uri.parse('$_baseUrl$path'), headers: _headers).timeout(const Duration(seconds: 20));
        if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
        return json.decode(r.body);
      }

      // ponytail: satu permintaan per playlist; kirim id lagu di /playlists bila playlist-nya sudah puluhan.
      final all = await Future.wait([for (final l in await get('/playlists') as List) get('/playlists/${l['id']}')]);
      offline = false;
      final body = json.encode([
        for (final l in all)
          {
            ..._normalize(Map<String, dynamic>.from(l as Map)),
            'ids': [for (final t in l['tracks'] as List) t['id']],
          },
      ]);
      p.setString(key, body);
      return _playlists = parsePlaylists(body);
    } catch (e) {
      print('Error fetching playlists: $e');
      final saved = p.getString(key);
      return saved == null ? null : parsePlaylists(saved);
    }
  }

  static List<Playlist> parsePlaylists(String body) => [
    for (final d in json.decode(body) as List) (head: Track.fromJson(d), ids: List<String>.from(d['ids'] as List)),
  ];

  /// /search di API: judul, artis (ejaan mirip), dan isi lirik (FTS5). Hanya id lagu; datanya sudah ada di HP.
  Future<List<String>> searchIds(String q) async {
    try {
      final r = await http
          .get(Uri.parse('$_baseUrl/search?q=${Uri.encodeQueryComponent(q)}'), headers: _headers)
          .timeout(const Duration(seconds: 10));
      offline = false;
      if (r.statusCode != 200) return const [];
      return [for (final t in (json.decode(r.body)['tracks'] as List? ?? const [])) t['id'] as String];
    } catch (_) {
      offline = true;
      return const [];
    }
  }

  /// /tracks/:id/recommendations: id lagu yang mirip (genre, artis, album, popularitas).
  Future<List<String>> recommendIds(String id, {Iterable<String> exclude = const []}) async {
    try {
      final ex = exclude.isEmpty ? '' : '&exclude=${exclude.join(',')}';
      final r = await http
          .get(Uri.parse('$_baseUrl/tracks/$id/recommendations?limit=20$ex'), headers: _headers)
          .timeout(const Duration(seconds: 10));
      offline = false;
      if (r.statusCode != 200) return const [];
      return [for (final t in json.decode(r.body) as List) t['id'] as String];
    } catch (_) {
      offline = true;
      return const [];
    }
  }

  /// Lirik dari backend. Proxy web: /lyrics/:id, lament-api langsung: /tracks/:id/lyrics.
  /// Baris lirik + waktu mulainya (ms, -1 bila lirik tidak tersinkron).
  Future<List<Lyric>?> getLyrics(String id) async {
    // Sekali diunduh, disimpan di HP sampai versi katalog berubah (getTracks). SharedPreferencesAsync membaca per
    // kunci, jadi lirik ratusan lagu tidak ikut dimuat ke memori setiap app dibuka.
    // Disimpan sebagai "ms<TAB>teks" per baris. lyr3_: lirik lyr2_ dari v1.1.6 ke bawah bisa bertiming lama, tidak dipakai.
    final p = SharedPreferencesAsync();
    final kept = await p.getStringList('lyr3_$id');
    if (kept != null) {
      return [
        for (final k in kept) (t: int.parse(k.substring(0, k.indexOf('\t'))), text: k.substring(k.indexOf('\t') + 1)),
      ];
    }
    try {
      final path = _baseUrl.endsWith('/api') ? '/lyrics/$id' : '/tracks/$id/lyrics';
      final r = await http.get(Uri.parse('$_baseUrl$path'), headers: _headers).timeout(const Duration(seconds: 15));
      offline = false;
      if (r.statusCode == 200) {
        final d = json.decode(r.body) as Map;
        final synced = d['synced'] == true;
        final lines = [
          for (final l in (d['lines'] as List? ?? const []))
            (t: synced ? ((l as Map)['t'] as num?)?.toInt() ?? -1 : -1, text: (l as Map)['text']?.toString() ?? ''),
        ];
        if (lines.isNotEmpty) p.setStringList('lyr3_$id', [for (final l in lines) '${l.t}\t${l.text}']);
        return lines;
      }
      if (r.statusCode == 404) return const [];
    } catch (e) {
      offline = true;
      print('Error fetching lyrics: $e');
    }
    return null; // gagal: coba lagi lain kali
  }

  /// true bila permintaan terakhir ke lament-api tidak sampai (internet mati atau server tidak terjangkau).
  /// Diperbarui oleh setiap permintaan, bukan hanya daftar lagu; banner di atas mini player mendengarkannya.
  final offlineNote = ValueNotifier(false);
  bool get offline => offlineNote.value;
  set offline(bool v) => offlineNote.value = v;

  /// Pesan maintenance dari admin (Settings > Lament API) atau null bila normal. Saat aktif, lament-api
  /// menjawab 503 untuk semua permintaan, jadi app menampilkan layar maintenance, bukan daftar yang rusak.
  final maintenance = ValueNotifier<String?>(null);

  Future<void> checkMaintenance() async {
    try {
      final r = await http.get(Uri.parse('$_baseUrl/maintenance')).timeout(const Duration(seconds: 10));
      final d = json.decode(r.body);
      final msg = (d['description'] as String? ?? '').trim();
      maintenance.value = d['lament_api'] == true ? (msg.isEmpty ? 'Lament sedang dalam perbaikan.' : msg) : null;
    } catch (_) {} // tidak terjangkau: banner offline yang menangani
  }

  Future<String?> getArtistImageUrl(String id) async {
    try {
      final url = '$_baseUrl/artists/${Uri.encodeComponent(id)}';
      final response = await http.get(Uri.parse(url), headers: _headers).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final Map<String, dynamic> artist = json.decode(response.body);
        if (artist['images'] != null && artist['images'].isNotEmpty) {
          String imageUrl = artist['images'][0]['url']?.toString() ?? '';
          return _extractRealUrl(imageUrl);
        }
        return null;
      }
    } catch (e) {
      print('Error fetching artist image: $e');
    }
    return null;
  }
}

typedef Lyric = ({int t, String text});

/// Foto artis (nama -> URL kecil 150, sedang 400, besar 800), diisi ApiService dari /artists.
final artistPhotos = ValueNotifier<Map<String, List<String>>>({});

/// Foto [artist] yang cukup tajam untuk [px] piksel, atau null bila artis belum punya foto.
String? artistPhoto(String artist, int px) {
  final l = artistPhotos.value[artist];
  if (l == null || l.isEmpty) return null;
  if (saveData) px = px.clamp(0, 300);
  return l[(px <= 64 ? 0 : px <= 300 ? 1 : 2).clamp(0, l.length - 1)];
}

/// Pengganti tombol suka (Lament tanpa akun): lagu yang mirip [t] masuk ke akhir antrian.
/// Hanya lagu yang ada di Library dan belum diputar/diantrikan. Hasil: jumlah yang ditambahkan.
Future<int> queueSimilar(Track t) async {
  // Yang sudah diputar (40 terakhir) dan yang sudah diantrikan tidak direkomendasikan lagi.
  final np = nowPlaying;
  final played = np.tracks.take(np.index + 1).map((x) => x.id).toList();
  final skip = {t.id, ...played.skip(max(0, played.length - 40)), for (final q in np.queue) q.id};
  final ids = await ApiService().recommendIds(t.id, exclude: skip);
  final byId = {for (final x in np.library) x.id: x};
  final add = [
    for (final id in ids)
      if (!skip.contains(id) && byId[id] != null) byId[id]!,
  ];
  if (add.isEmpty) return 0;
  nowPlaying.queue.addAll(spreadShuffle(add));
  nowPlaying.changed();
  return add.length;
}

final _lyrics = <String, List<Lyric>>{};
final _lyricsPending = <String>{};

/// Baris lirik lagu: data contoh untuk lagu demo, selain itu dari backend (sekali per lagu, di-cache).
/// null = sedang dimuat; layar diperbarui lewat nowPlaying saat lirik datang.
/// Baris "reff": baris yang paling sering diulang (minimal 12 huruf), kemunculan pertamanya.
/// Tanpa pengulangan: baris di sepertiga lagu. null bila lirik tidak punya waktu (data contoh).
Lyric? hookOf(List<Lyric> l) {
  String k(Lyric x) => x.text.trim().toLowerCase();
  final lines = [
    for (final x in l)
      if (x.t >= 0 && x.text.trim().length >= 12) x,
  ];
  if (lines.isEmpty) return null;
  final n = <String, int>{};
  for (final x in lines) {
    n[k(x)] = (n[k(x)] ?? 0) + 1;
  }
  final best = lines.reduce((a, b) => n[k(b)]! > n[k(a)]! ? b : a);
  return n[k(best)]! > 1 ? best : lines[lines.length ~/ 3];
}

List<Lyric>? lyricsOf(Track t) {
  final demo = demoLyrics[t.id];
  if (demo != null) return _lyrics[t.id] ??= [for (final l in demo) (t: -1, text: l)];
  final hit = _lyrics[t.id];
  if (hit != null) return hit;
  if (!_lyricsFailed.contains(t.id) && _lyricsPending.add(t.id)) {
    ApiService().getLyrics(t.id).then((l) {
      _lyricsPending.remove(t.id);
      if (l == null) {
        // Gagal (jaringan, 429): jangan langsung minta lagi. Dulu tiap gagal memicu build -> minta lagi -> gagal,
        // tanpa jeda, sampai jatah request habis dan lirik lagu lain ikut gagal. Coba lagi 20 dtk kemudian.
        _lyricsFailed.add(t.id);
        Timer(const Duration(seconds: 20), () {
          _lyricsFailed.remove(t.id);
          if (nowPlaying.track?.id == t.id) nowPlaying.changed();
        });
      } else {
        _lyrics[t.id] = l;
      }
      nowPlaying.changed();
      _syncLine();
    });
  }
  return null;
}

final _lyricsFailed = <String>{};

/// Lirik [t] baru saja gagal dimuat (akan dicoba lagi otomatis).
bool lyricsFailed(Track t) => _lyricsFailed.contains(t.id);

/// Baris yang sedang dinyanyikan pada lagu [t] (-1 sebelum baris pertama). Lirik bertanda waktu
/// mengikuti posisi audio; lirik tanpa waktu dibagi rata sepanjang lagu.
int lineAt(Track t) {
  final l = _lyrics[t.id];
  if (l == null || l.isEmpty || nowPlaying.track?.id != t.id) return -1;
  if (l.first.t < 0) return (nowPlaying.pos * l.length).floor().clamp(0, l.length - 1);
  final ms = nowPlaying.position.inMilliseconds;
  var i = -1;
  while (i + 1 < l.length && l[i + 1].t <= ms) {
    i++;
  }
  return i;
}

/// Berubah hanya saat lagu pindah baris: lirik digambar ulang sekali per baris, bukan tiap 200 ms.
final ValueNotifier<int> activeLine = () {
  nowPlaying.progress.addListener(_syncLine);
  nowPlaying.addListener(_syncLine);
  return ValueNotifier(-1);
}();

void _syncLine() {
  final t = nowPlaying.track;
  activeLine.value = t == null ? -1 : lineAt(t);
}
