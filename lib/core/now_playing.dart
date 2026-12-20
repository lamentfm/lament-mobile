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
    final ms = _startAt?.inMilliseconds ?? (_loaded == t.id ? _p.position.inMilliseconds : 0);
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
      'playing': playing,
    }).catchError((_) => null); // iOS/tes: belum ada pasangan native
  }

  AudioPlayer _p = _newPlayer();
  AudioPlayer _n = _newPlayer();
  String? _loaded; // id lagu yang dimuat di _p
  String? _nextId; // id lagu yang dimuat di _n
  final _subs = <StreamSubscription>[];
  Timer? _preloadTimer;

  /// Jaringan putus di tengah lagu: ExoPlayer menyerah setelah beberapa detik dan player jadi idle.
  /// Muat ulang dari detik terakhir dengan jeda 2, 4, 8, 16, lalu tiap 20 dtk (~2,5 menit), baru tampilkan error.
  static const _maxRetries = 10;
  int _retries = 0;
  Timer? _retryTimer;
  DateTime _failedAt = DateTime(0);

  void _retryLater(Object e) {
    final t = track;
    if (t == null) return;
    // Satu kegagalan muat dilaporkan dua kali (errorStream dan setAudioSource): hitung sekali.
    final now = DateTime.now();
    if (now.difference(_failedAt) < const Duration(seconds: 1)) return;
    _failedAt = now;
    debugPrint('Audio terputus (${t.title}), coba lagi ke-${_retries + 1}: $e');
    if (_p.position > Duration.zero) _startAt = _p.position;
    _loaded = null; // Play/coba lagi berikutnya memuat ulang, bukan play() ke player yang mati
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: min(2 << _retries++, 20)), () {
      if (track?.id == t.id && _retries > 0) _start();
    });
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
  Duration get position => _loaded == track?.id ? _p.position : Duration.zero;

  Track? get track => tracks.isEmpty ? null : tracks[index];

  /// Lagu sesudah yang sekarang: antrian manual dulu, lalu sumber.
  Track? get upNext => queue.isNotEmpty ? queue.first : (index + 1 < tracks.length ? tracks[index + 1] : null);

  /// Dengarkan player aktif saja; event player cadangan diabaikan.
  void _attach() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs
      ..clear()
      ..add(_p.positionStream.listen((d) {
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
      ..add(_p.errorStream.listen((e) {
        if (_retries < _maxRetries) {
          _retryLater(e);
        } else {
          _loaded = null; // jatah coba ulang habis: Play manual tetap memuat ulang
        }
      }))
      ..add(_p.processingStateStream.listen((s) {
        if (s == ProcessingState.ready) _retries = 0;
        if (s != ProcessingState.completed) return;
        if (repeat) {
          _p.seek(Duration.zero);
        } else if (upNext != null) {
          next();
        } else if (autoplay && track != null) {
          // Pengaturan "Putar otomatis lagu serupa": daftar habis -> lagu mirip dari API, lalu lanjut.
          queueSimilar(track!).then((n) => n > 0 ? next() : _p.pause());
        } else {
          _p.pause();
        }
      }));
  }

  /// Muat lagu sekarang (bila belum) ke _p. Lagu yang sudah disiapkan di _n tinggal ditukar.
  Future<void> _prepare() async {
    final t = track;
    if (t == null || t.audioUrl.isEmpty || _loaded == t.id) return;
    _loaded = t.id;
    // Dimuat ulang setelah jaringan putus: bar tetap di detik terakhir, bukan lompat ke 0:00.
    final at = _startAt;
    progress.value = at != null && t.duration > 0 ? (at.inMilliseconds / (t.duration * 1000)).clamp(0.0, 1.0) : 0;
    if (_nextId == t.id) {
      final old = _p;
      _p = _n;
      _n = old;
      _nextId = null;
      _attach();
      old.stop();
      return;
    }
    try {
      await _p.setAudioSource(_source(t));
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
    try {
      await _prepare();
      final at = _startAt;
      if (at != null) await _p.seek(at);
      _startAt = null;
      _p.play(); // tidak di-await: future-nya baru selesai saat lagu berhenti
      _count(t);
      _preloadTimer?.cancel();
      _preloadTimer = Timer(const Duration(seconds: 5), _preloadNext);
    } on PlayerInterruptedException {
      // lagu diganti sebelum selesai dimuat: biarkan pemuatan yang baru
    } catch (e) {
      if (_retries > 0 && _retries < _maxRetries) return _retryLater(e); // masih dalam masa coba ulang: jangan tampilkan error
      _retries = 0;
      debugPrint('Audio gagal dimuat (${t.title}): $e');
      loadError.value = null; // pesan sama berturut-turut tetap memicu listener
      loadError.value = e is PlayerException ? '${e.code} ${e.message ?? ''}'.trim() : '$e';
      _loaded = null;
      playing = false;
      notifyListeners();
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
    tracks = t;
    this.source = source;
    index = i;
    notifyListeners();
    _start();
  }

  void seek(double p) {
    _startAt = null; // posisi pilihan pengguna menggantikan posisi lanjutan
    progress.value = p.clamp(0, 1);
    final d = _p.duration ?? Duration(seconds: track?.duration ?? 0);
    if (_loaded == track?.id) _p.seek(d * progress.value).then((_) => _syncMedia());
  }

  /// Lompat ke waktu tertentu (tap baris lirik).
  void seekTo(Duration d) {
    final total = (_p.duration ?? Duration(seconds: track?.duration ?? 0)).inMilliseconds;
    if (total > 0) seek(d.inMilliseconds / total);
  }

  void toggle() {
    // Setelah error player idle walau playing masih true: Play harus memuat ulang, bukan menjeda.
    if (_p.playing && _p.processingState != ProcessingState.idle) {
      _retryTimer?.cancel();
      _retries = 0;
      _p.pause();
    } else {
      _start();
    }
  }

  void next() {
    _startAt = null;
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

  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
  }

  void toggleRepeat() {
    repeat = !repeat;
    notifyListeners();
  }
}

final nowPlaying = NowPlaying();

/// Bagian yang mengikuti posisi lagu (seek bar, waktu, sisa).
Widget atPos(Widget Function(double p) build) =>
    ValueListenableBuilder<double>(valueListenable: nowPlaying.progress, builder: (_, p, _) => build(p));
