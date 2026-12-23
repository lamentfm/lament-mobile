import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track.dart';
import '../widgets/cover.dart' show Cover, artistNames, coverCache;
import 'api_service.dart' show queueSimilar;
import 'config.dart';

/// CDN Lament hanya melayani permintaan dengan Referer situs Lament (aturan Cloudflare), seperti browser web.
/// ponytail: Referer bisa dipalsukan siapa saja; ganti dengan token bertanda tangan bila CDN dikunci.
/// Pengaturan "Hemat data" (ThemeProvider mengisi nilai tersimpannya): cover paling besar ukuran sedang,
/// lagu dan cover berikutnya tidak diunduh duluan.
bool saveData = false;

void setSaveData(bool v) => saveData = v;

const _cdnHeaders = {'Referer': '$webUrl/'};

/// Mulai bunyi setelah 1 dtk audio terunduh (bawaan ExoPlayer 2,5 dtk; 1 dtk = ~20 KB, nyaris tak terasa).
/// Setelah tersendat tunggu 4 dtk (bawaan 5): di sinyal naik-turun tidak putus-sambung tiap 1,5 dtk.
/// Simpan 20-40 dtk ke depan.
const _load = AudioLoadConfiguration(
  androidLoadControl: AndroidLoadControl(
    minBufferDuration: Duration(seconds: 20),
    maxBufferDuration: Duration(seconds: 40),
    bufferForPlaybackDuration: Duration(seconds: 1),
    bufferForPlaybackAfterRebufferDuration: Duration(seconds: 4),
  ),
);

// Header diteruskan langsung ke ExoPlayer untuk playlist dan tiap segmen HLS (tanpa proxy lokal).
AudioPlayer _newPlayer() => AudioPlayer(useProxyForRequestHeaders: false, audioLoadConfiguration: _load);

/// Volume rata: lagu yang lebih keras dari -12 LUFS dikecilkan ke situ, jadi semua lagu terdengar sama keras.
/// Tidak pernah dikeraskan (volume maksimal 1). Lagu yang belum diukur dianggap biasa (-8.5).
double _level(Track t) => min(1.0, pow(10, (-12 - (t.loudness ?? -8.5)) / 20).toDouble());

AudioSource _source(Track t) => AudioSource.uri(Uri.parse(t.audioUrl), headers: _cdnHeaders);

/// Lagu yang sedang diputar + antrian, dibagi mini player, Home, player, lirik, antrian.
///
/// Dua player: [_p] memutar lagu sekarang, [_n] sudah memuat lagu berikutnya. Next menukar keduanya,
/// jadi lagu berikutnya langsung bunyi tanpa menunggu jaringan.
class NowPlaying extends ChangeNotifier {
  NowPlaying() {
    _attach();
    addListener(_syncMedia);
    addListener(_saveLast);
  }

  /// Lagu terakhir + posisinya disimpan di HP: dibuka lagi = banner dan mini player melanjutkan lagu itu.
  int _savedAt = 0;
  void _saveLast() {
    final t = track;
    if (t == null) return;
    _savedAt = DateTime.now().millisecondsSinceEpoch;
    // Posisi lanjutan yang belum di-seek menang: selama audio dimuat posisi pemutar masih 0.
    final ms = (_startAt ?? (_lastPosId == t.id ? _lastPos : Duration.zero)).inMilliseconds;
    SharedPreferences.getInstance().then((p) => p
      ..setString('lastTrack', t.id)
      ..setInt('lastPos', ms));
  }

  // Kontrol musik di notifikasi, layar kunci, dan panel kontrol (MainActivity: MediaSession bawaan Android).
  static const _media = MethodChannel('lament/media');
  bool _mediaReady = false;
  String? _artFor; // id lagu yang cover-nya sudah dicari
  String? _art; // path file cover di cache HP

  Future<void> _syncMedia() async {
    final t = track;
    if (t == null) return;
    if (!_mediaReady) {
      _mediaReady = true; // didaftarkan saat lagu pertama, bukan di konstruktor (tes tanpa binding)
      _media.setMethodCallHandler((c) async {
        switch (c.method) {
          case 'play':
            if (!playing) toggle();
          case 'pause':
            if (playing) toggle();
          case 'next':
            next();
          case 'prev':
            prev();
          case 'seek':
            seekTo(Duration(milliseconds: c.arguments as int));
          case 'online':
            // Jaringan kembali: coba sekarang, bukan menunggu sisa jeda coba-ulang (sampai 20 dtk).
            if (_want && _retryTimer?.isActive == true) {
              _retryTimer!.cancel();
              _start();
            }
        }
      });
    }
    if (_artFor != t.id) {
      _artFor = t.id;
      _art = null;
      final url = Cover.url(t, 300);
      if (url.isNotEmpty) {
        try {
          _art = (await coverCache.getSingleFile(url, headers: _cdnHeaders)).path;
        } catch (_) {}
      }
      if (track?.id != t.id) return; // lagu sudah berganti saat cover dicari
    }
    _media.invokeMethod('update', {
      'title': t.title,
      'artist': artistNames(t),
      'album': t.albumTitle ?? '',
      'art': _art,
      'duration': (_p.duration ?? Duration(seconds: t.duration)).inMilliseconds,
      'position': position.inMilliseconds,
      // Selama dicoba ulang tetap "main": foreground service dan kunci CPU/WiFi tidak dilepas.
      'playing': playing || _want,
    }).catchError((_) => null); // iOS/tes: belum ada pasangan native
  }

  AudioPlayer _p = _newPlayer();
  AudioPlayer _n = _newPlayer();
  String? _loaded; // id lagu yang dimuat di _p
  String? _nextId; // id lagu yang dimuat di _n
  final _subs = <StreamSubscription>[];
  Timer? _preloadTimer;

  /// Pengguna ingin lagu berbunyi (Play ditekan, belum Jeda). Selama ini benar, putus/macet terus dicoba ulang.
  bool _want = false;

  /// Detik terakhir yang benar-benar terputar dari lagu [_lastPosId]. Dipakai saat memuat ulang dan disimpan
  /// ke HP, jadi lagu lanjut dari situ, bukan dari 0:00, apa pun yang terjadi pada player.
  Duration _lastPos = Duration.zero;
  String? _lastPosId;

  /// Jaringan putus atau macet di tengah lagu: muat ulang dari detik terakhir dengan jeda 2, 4, 8, 16,
  /// lalu tiap 20 dtk, tanpa batas selama pengguna belum menekan Jeda.
  int _retries = 0;
  Timer? _retryTimer;
  Timer? _stallTimer;
  DateTime _failedAt = DateTime(0);

  void _retryLater(Object e) {
    final t = track;
    if (t == null || !_want) return;
    // Pemuatan lagu sebelumnya dibatalkan karena Next/Prev cepat ("Connection aborted"), bukan jaringan putus.
    // Dulu dicoba ulang: 2 dtk kemudian lagu tujuan dimuat ulang dan intronya terputar dua kali.
    if (e is PlayerException && e.code == 10000000) return;
    // Satu kegagalan muat dilaporkan dua kali (errorStream dan setAudioSource): hitung sekali.
    final now = DateTime.now();
    if (now.difference(_failedAt) < const Duration(seconds: 1)) return;
    _failedAt = now;
    debugPrint('Audio terputus (${t.title}), coba lagi ke-${_retries + 1}: $e');
    _loaded = null; // coba lagi = muat ulang, bukan play() ke player yang mati
    _stallTimer?.cancel();
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: min(2 << min(_retries++, 4), 20)), () {
      if (track?.id == t.id && _want) _start();
    });
  }

  /// Menunggu data lebih dari 15 dtk tanpa error (koneksi menggantung): anggap putus dan muat ulang.
  /// Tersendat biasa di sinyal lemah selesai dalam beberapa detik (lihat _load).
  void _watchStall() {
    _stallTimer?.cancel();
    _stallTimer = Timer(const Duration(seconds: 15), () {
      if (_want && _p.processingState == ProcessingState.buffering) _retryLater('macet 15 dtk tanpa data');
    });
  }

  void _queueRandom() {
    final pool = spreadShuffle([
      for (final x in library)
        if (x.id != track?.id && x.audioUrl.isNotEmpty) x,
    ]);
    if (pool.isEmpty) return _stopAtEnd();
    queue.addAll(pool.take(10));
    next();
  }

  /// Berhenti di akhir dan kembali ke 0:00: Play berikutnya mengulang lagu, bukan diam di ujung.
  void _stopAtEnd() {
    _pause();
    _p.seek(Duration.zero);
  }

  void _pause() {
    _want = false;
    _retryTimer?.cancel();
    _stallTimer?.cancel();
    _retries = 0;
    _p.pause();
  }

  List<Track> library = []; // semua lagu dari API (atau data contoh)
  List<Track> tracks = []; // sumber yang sedang diputar (Library / album / hasil cari)
  String source = 'Library';
  int index = 0;
  final List<Track> queue = []; // "Berikutnya di antrian", ditambah manual
  bool playing = false;

  /// Alasan lagu terakhir gagal dimuat, ditampilkan layar utama sebagai snackbar.
  final loadError = ValueNotifier<String?>(null);
  bool shuffle = false;
  bool repeat = false;

  /// Posisi 0..1. Terpisah dari notifyListeners supaya hanya seek bar dan waktu yang digambar ulang
  /// beberapa kali per detik, bukan seluruh layar.
  final progress = ValueNotifier<double>(0);
  double get pos => progress.value;
  Duration get position => _loaded == track?.id && _p.processingState != ProcessingState.idle
      ? _p.position
      : (_lastPosId == track?.id ? _lastPos : Duration.zero);

  Track? get track => tracks.isEmpty ? null : tracks[index];

  /// Lagu sesudah yang sekarang: antrian manual dulu, lalu sumber.
  Track? get upNext => queue.isNotEmpty ? queue.first : (index + 1 < tracks.length ? tracks[index + 1] : null);

  /// Dengarkan player aktif saja; event player cadangan diabaikan.
  void _attach() {
    for (final s in _subs) {
      s.cancel();
    }
    _stallTimer?.cancel();
    _subs
      ..clear()
      ..add(_p.positionStream.listen((d) {
        final st = _p.processingState;
        if (_loaded != null && _loaded == track?.id && d > Duration.zero &&
            st != ProcessingState.idle && st != ProcessingState.loading) {
          _lastPos = d;
          _lastPosId = _loaded;
        }
        final ms = (_p.duration ?? Duration(seconds: track?.duration ?? 0)).inMilliseconds;
        if (ms > 0) progress.value = (d.inMilliseconds / ms).clamp(0.0, 1.0);
        // Saat diputar: posisi ikut disimpan tiap 10 detik (app bisa ditutup paksa kapan saja).
        if (playing && DateTime.now().millisecondsSinceEpoch - _savedAt > 10000) _saveLast();
      }))
      ..add(_p.playingStream.listen((v) {
        if (v == playing) return;
        playing = v;
        notifyListeners();
      }))
      ..add(_p.errorStream.listen(_retryLater))
      ..add(_p.processingStateStream.listen((s) {
        if (s == ProcessingState.ready) {
          _retries = 0;
          _stallTimer?.cancel();
        }
        if (s == ProcessingState.buffering && _want) _watchStall();
        if (s != ProcessingState.completed) return;
        if (repeat) {
          _p.seek(Duration.zero);
        } else if (upNext != null) {
          next();
        } else if (autoplay && track != null) {
          // Pengaturan "Putar otomatis lagu serupa": daftar habis -> lagu mirip dari API, lalu lanjut.
          // API gagal/kosong -> lagu acak dari katalog: musik tidak berhenti di ujung lagu.
          queueSimilar(track!).then((n) => n > 0 ? next() : _queueRandom());
        } else {
          _stopAtEnd();
        }
      }));
  }

  /// Muat lagu sekarang (bila belum) ke _p, langsung di detik [at]. Lagu yang sudah disiapkan di _n
  /// tinggal ditukar. true = sudah dimuat di [at] (tidak perlu seek lagi).
  Future<bool> _prepare(Duration? at) async {
    final t = track;
    if (t == null || t.audioUrl.isEmpty || _loaded == t.id) return false;
    _loaded = t.id;
    // Dimuat ulang setelah jaringan putus: bar tetap di detik terakhir, bukan lompat ke 0:00.
    progress.value = at != null && t.duration > 0 ? (at.inMilliseconds / (t.duration * 1000)).clamp(0.0, 1.0) : 0;
    if (_nextId == t.id) {
      final old = _p;
      _p = _n;
      _n = old;
      _nextId = null;
      _attach();
      old.stop();
      return false;
    }
    try {
      // Langsung mulai di detik itu: tidak ada jeda di 0:00 yang bisa terputar bila seek terlambat/gagal.
      await _p.setAudioSource(_source(t), initialPosition: at);
      return true;
    } on PlayerInterruptedException {
      rethrow; // diganti lagu lain; _loaded sudah milik lagu itu
    } catch (_) {
      if (_loaded == t.id) _loaded = null; // gagal: Play berikutnya mencoba lagi
      rethrow;
    }
  }

  /// Putar lagu sekarang, lalu siapkan lagu berikutnya setelah lagu ini lancar (tidak berebut jaringan).
  Future<void> _start() async {
    final t = track;
    if (t == null || t.audioUrl.isEmpty) return; // data contoh tanpa audio
    _want = true;
    _retryTimer?.cancel();
    if (_loaded == t.id && _p.processingState == ProcessingState.idle) _loaded = null; // player mati: muat ulang
    try {
      if (_loaded == t.id && _p.processingState == ProcessingState.completed) await _p.seek(Duration.zero); // sudah habis: ulang
      // Lanjut dari detik terakhir bila lagu ini perlu dimuat ulang (putus, app dibuka lagi).
      final at = _startAt ?? (_loaded != t.id && _lastPosId == t.id && _lastPos > Duration.zero ? _lastPos : null);
      if (!await _prepare(at) && at != null) await _p.seek(at);
      _startAt = null;
      await _p.setVolume(_level(t));
      debugPrint('Volume ${t.title}: ${_p.volume.toStringAsFixed(2)} (${t.loudness ?? '-'} LUFS)');
      _p.play(); // tidak di-await: future-nya baru selesai saat lagu berhenti
      _count(t);
      _preloadTimer?.cancel();
      _preloadTimer = Timer(const Duration(seconds: 5), _preloadNext);
    } on PlayerInterruptedException {
      // lagu diganti sebelum selesai dimuat: biarkan pemuatan yang baru
    } catch (e) {
      // Pesan hanya sekali di kegagalan pertama; setelah itu terus dicoba diam-diam sampai berhasil atau Jeda.
      if (_retries == 0) {
        debugPrint('Audio gagal dimuat (${t.title}): $e');
        loadError.value = null; // pesan sama berturut-turut tetap memicu listener
        loadError.value = e is PlayerException ? '${e.code} ${e.message ?? ''}'.trim() : '$e';
      }
      _loaded = null;
      _retryLater(e);
    }
  }

  Future<void> _preloadNext() async {
    if (saveData) return; // Hemat data: lagu berikutnya baru diunduh saat diputar
    final n = upNext;
    if (n == null || n.audioUrl.isEmpty || n.id == _nextId || n.id == _loaded) return;
    _nextId = n.id;
    try {
      await _n.setAudioSource(_source(n));
    } catch (_) {
      if (_nextId == n.id) _nextId = null; // gagal: dimuat biasa saat diputar
    }
  }

  /// Pengaturan "Putar otomatis lagu serupa" (ThemeProvider mengisi nilai tersimpannya).
  bool autoplay = true;

  Duration? _startAt;

  /// Berapa kali tiap lagu diputar di HP ini ("Paling sering diputar" di Library). Satu putaran per lagu dimulai.
  final playCounts = <String, int>{};
  String? _counted;

  void _count(Track t) {
    if (_counted == t.id) return; // lanjut setelah jeda bukan putaran baru
    _counted = t.id;
    playCounts[t.id] = (playCounts[t.id] ?? 0) + 1;
    SharedPreferences.getInstance().then((p) => p.setString('playCounts', json.encode(playCounts)));
  }

  void seed(List<Track> t) {
    if (library.isEmpty) {
      SharedPreferences.getInstance().then((p) {
        final m = json.decode(p.getString('playCounts') ?? '{}') as Map;
        m.forEach((k, v) => playCounts.putIfAbsent(k as String, () => (v as num).toInt()));
      });
    }
    library = t;
    if (tracks.isNotEmpty || t.isEmpty || _seeding) return;
    _seeding = true;
    SharedPreferences.getInstance().then((p) {
      _seeding = false;
      if (tracks.isNotEmpty) return; // sudah memutar sesuatu selagi menunggu
      // Lagu terakhir dari sesi sebelumnya; baru install = lagu acak (tiap orang beda), langsung disimpan.
      var i = t.indexWhere((x) => x.id == p.getString('lastTrack'));
      final resume = i >= 0;
      if (!resume) i = Random().nextInt(t.length);
      tracks = t;
      index = i;
      final at = resume ? p.getInt('lastPos') ?? 0 : 0;
      if (at > 0) {
        _startAt = Duration(milliseconds: at);
        final total = t[i].duration * 1000;
        if (total > 0) progress.value = (at / total).clamp(0.0, 1.0);
      }
      // Audio tidak disiapkan di sini: tiap buka aplikasi = playlist + potongan HLS diunduh dari R2 walau
      // tidak diputar. Play pertama memuatnya (_start), lalu seek ke _startAt.
      notifyListeners();
    });
  }

  bool _seeding = false;

  /// [at]: mulai dari detik itu (kartu "Langsung ke reff").
  void play(List<Track> t, int i, {String source = 'Library', Duration? at}) {
    _startAt = at;
    _lastPosId = null;
    tracks = t;
    this.source = source;
    index = i;
    if (shuffle) _shuffleRest();
    notifyListeners();
    _start();
  }

  void seek(double p) {
    _startAt = null; // posisi pilihan pengguna menggantikan posisi lanjutan
    progress.value = p.clamp(0, 1);
    final d = _p.duration ?? Duration(seconds: track?.duration ?? 0);
    if (_loaded == track?.id && _p.processingState != ProcessingState.idle) {
      _p.seek(d * progress.value).then((_) => _syncMedia());
    } else {
      _startAt = d * progress.value; // belum/tidak termuat: Play berikutnya mulai di sini
    }
  }

  /// Lompat ke waktu tertentu (tap baris lirik).
  void seekTo(Duration d) {
    final total = (_p.duration ?? Duration(seconds: track?.duration ?? 0)).inMilliseconds;
    if (total > 0) seek(d.inMilliseconds / total);
  }

  void toggle() {
    // Sedang dicoba ulang (player idle setelah error): Play = coba sekarang juga, bukan menjeda.
    if (_want && _p.playing && _p.processingState != ProcessingState.idle) {
      _pause();
    } else {
      _start();
    }
  }

  bool _fetchingNext = false;

  void next() {
    _startAt = null;
    _lastPosId = null;
    if (queue.isEmpty && index + 1 >= tracks.length && track != null) {
      // Ujung daftar: Next = lagu serupa (gagal/kosong: acak), sama seperti saat lagu habis.
      // Dulu di sini Next hanya mengulang lagu yang sama.
      if (_fetchingNext) return;
      _fetchingNext = true;
      queueSimilar(track!).then((n) {
        _fetchingNext = false;
        n > 0 ? next() : _queueRandom();
      });
      return;
    }
    if (queue.isNotEmpty) {
      final t = queue.removeAt(0);
      tracks = [...tracks]..insert(index + 1, t);
    }
    if (index + 1 < tracks.length) index++;
    notifyListeners();
    _start();
  }

  /// Seperti pemutar lain: lewat 3 detik = ulang lagu ini, selain itu lagu sebelumnya.
  void prev() {
    if (_p.position > const Duration(seconds: 3) || index == 0) {
      _p.seek(Duration.zero).then((_) => _syncMedia());
      return;
    }
    index--;
    _startAt = null;
    _lastPosId = null;
    notifyListeners();
    _start();
  }

  void playNext(Track t) {
    queue.insert(0, t);
    notifyListeners();
  }

  void addToQueue(Track t) {
    queue.add(t);
    notifyListeners();
  }

  void clearQueue() {
    queue.clear();
    notifyListeners();
  }

  /// Setelah antrian diubah langsung (geser urutan).
  void changed() => notifyListeners();

  List<Track>? _order; // urutan asli sumber selama acak aktif, dipulihkan saat acak dimatikan

  /// Acak lagu sesudah yang sekarang; yang sudah diputar dan yang sedang diputar tetap di tempatnya.
  void _shuffleRest() {
    _order = tracks;
    tracks = [...tracks.take(index + 1), ...spreadShuffle(tracks.skip(index + 1))];
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    if (shuffle) {
      _shuffleRest();
    } else if (_order != null) {
      final i = _order!.indexWhere((x) => x.id == track?.id);
      if (i >= 0) {
        tracks = _order!;
        index = i;
      }
      _order = null;
    }
    notifyListeners();
  }

  void toggleRepeat() {
    repeat = !repeat;
    notifyListeners();
  }
}

final nowPlaying = NowPlaying();

/// Acak ala Spotify: lagu tiap artis disebar merata dengan titik awal acak, lalu digabung.
/// Acak murni bisa menumpuk satu artis berturut-turut; ini tidak, kecuali satu artis lebih dari separuh daftar.
List<Track> spreadShuffle(Iterable<Track> l, [Random? r]) {
  r ??= Random();
  String artist(Track t) => t.artists.isEmpty ? t.id : t.artists.first.name;
  final by = <String, List<Track>>{};
  for (final t in l) {
    (by[artist(t)] ??= []).add(t);
  }
  final at = <(double, Track)>[];
  for (final g in by.values) {
    g.shuffle(r);
    final step = 1 / g.length, start = r.nextDouble() * step;
    for (var i = 0; i < g.length; i++) {
      at.add((start + i * step + (r.nextDouble() - .5) * step * .2, g[i]));
    }
  }
  at.sort((a, b) => a.$1.compareTo(b.$1));
  final out = [for (final x in at) x.$2];
  // Sebaran saja masih bisa menempelkan dua lagu satu artis: majukan lagu artis lain terdekat ke sela itu.
  for (var i = 1; i < out.length; i++) {
    if (artist(out[i]) != artist(out[i - 1])) continue;
    final a = artist(out[i]);
    final j = out.indexWhere((x) => artist(x) != a, i + 1);
    if (j >= 0) {
      out.insert(i, out.removeAt(j));
      continue;
    }
    // Di belakang tinggal artis ini: pindahkan lagu ini ke sela depan yang kiri-kanannya artis lain.
    var k = 0;
    while (k < i && (artist(out[k]) == a || (k > 0 && artist(out[k - 1]) == a))) {
      k++;
    }
    if (k == i) break; // tidak ada sela: satu artis lebih dari separuh daftar
    out.insert(k, out.removeAt(i));
  }
  return out;
}

/// Bagian yang mengikuti posisi lagu (seek bar, waktu, sisa).
Widget atPos(Widget Function(double p) build) =>
    ValueListenableBuilder<double>(valueListenable: nowPlaying.progress, builder: (_, p, _) => build(p));
