import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'now_playing.dart';

/// Versi "1.10.0" lebih baru dari "1.9.9" (dibandingkan sebagai angka, bukan teks).
bool isNewer(String a, String b) {
  final x = a.split('.').map(int.parse).toList(), y = b.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] > y[i];
  }
  return false;
}

/// Hash milik [file] di isi SHA256SUMS.txt ("hash *file" atau "hash  file"), null bila tidak ada.
String? shaFor(String sums, String file) =>
    RegExp('^([0-9a-f]{64}) [ *]${RegExp.escape(file)}\\s*\$', multiLine: true).firstMatch(sums)?.group(1);

enum UpdateStep { none, available, downloading, ready, installing, failed }

final updater = Updater();

/// Update dari GitHub Releases. Pertama kali user mengetuk Update dan memberi izin instal; sesudah itu
/// (Android 12+, WiFi) versi baru diunduh sendiri dan dipasang saat app ditinggal tanpa lagu berjalan.
class Updater extends ChangeNotifier with WidgetsBindingObserver {
  static const _ch = MethodChannel('lament/update');
  static const _repo = 'https://github.com/lamentfm/lament-mobile/releases';
  static const _asked = 'updateAsked'; // izin instal sedang diminta: lanjutkan update begitu diberikan

  UpdateStep step = UpdateStep.none;
  String current = '', version = '';
  int percent = 0;
  bool _started = false, _auto = false;
  DateTime _checked = DateTime(0);

  void _set(UpdateStep s) {
    step = s;
    notifyListeners();
  }

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _ch.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'progress':
          percent = call.arguments as int;
          notifyListeners();
        case 'needsTap':
          _auto = false;
          _set(UpdateStep.ready);
        case 'failed':
          _fail(call.arguments);
      }
    });
    check();
  }

  void _fail(Object? why) {
    debugPrint('update gagal: $why');
    _auto = false;
    _set(UpdateStep.failed);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _auto && step == UpdateStep.ready && !nowPlaying.playing) {
      _install(auto: true);
    }
    if (state == AppLifecycleState.resumed) {
      _resumeAsked();
      if (DateTime.now().difference(_checked).inHours >= 6) check();
    }
  }

  /// true = ada versi baru, false = sudah terbaru, null = gagal mengecek.
  Future<bool?> check() async {
    if (step == UpdateStep.downloading || step == UpdateStep.ready || step == UpdateStep.installing) return true;
    try {
      final info = (await _ch.invokeMapMethod<String, Object?>('info'))!;
      current = info['version'] as String;
      notifyListeners();
      // Alihan /latest berisi tag rilis terakhir. Bukan api.github.com: batasnya 60 per jam per IP, dan
      // satu IP operator seluler dipakai banyak orang.
      final req = http.Request('HEAD', Uri.parse('$_repo/latest'))..followRedirects = false;
      final res = await req.send().timeout(const Duration(seconds: 15));
      final tag = RegExp(r'/tag/v(\d+\.\d+\.\d+)$').firstMatch(res.headers['location'] ?? '')?.group(1);
      if (tag == null) return null;
      _checked = DateTime.now();
      if (!isNewer(tag, current)) {
        _ch.invokeMethod('clean'); // APK sisa update yang sudah terpasang
        _set(UpdateStep.none);
        return false;
      }
      version = tag;
      _set(UpdateStep.available);
      if (await _resumeAsked()) return true;
      if (info['auto'] == true) {
        _auto = true;
        _download();
      }
      return true;
    } catch (e) {
      debugPrint('cek update gagal: $e'); // offline: dicoba lagi saat app dibuka berikutnya
      return null;
    }
  }

  /// Android bisa menutup app saat izin instal diberikan, jadi niat update disimpan, bukan hanya di memori.
  Future<bool> _resumeAsked() async {
    if (step != UpdateStep.available) return false;
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_asked) != true) return false;
    await p.remove(_asked);
    if (!await _allowed()) return false;
    update();
    return true;
  }

  Future<bool> _allowed() async => (await _ch.invokeMapMethod<String, Object?>('info'))!['allowed'] == true;

  /// Tombol di banner: minta izin bila belum ada, unduh, lalu pasang.
  Future<void> update() async {
    if (step == UpdateStep.downloading || step == UpdateStep.installing) return;
    if (!await _allowed()) {
      await (await SharedPreferences.getInstance()).setBool(_asked, true);
      await _ch.invokeMethod('askPermission');
      return;
    }
    if (step == UpdateStep.ready || await _download()) await _install(auto: false);
  }

  Future<bool> _download() async {
    percent = 0;
    _set(UpdateStep.downloading);
    try {
      final info = (await _ch.invokeMapMethod<String, Object?>('info'))!;
      final base = '$_repo/download/v$version';
      final sums = await http.get(Uri.parse('$base/SHA256SUMS.txt')).timeout(const Duration(seconds: 15));
      var file = 'lament-v$version-${info['abi']}.apk';
      if (shaFor(sums.body, file) == null) file = 'lament-v$version-universal.apk';
      final sha = shaFor(sums.body, file);
      if (sha == null) throw Exception('$file tidak ada di SHA256SUMS.txt');
      await _ch.invokeMethod('download', {'url': '$base/$file', 'sha256': sha});
      _set(UpdateStep.ready);
      return true;
    } catch (e) {
      _fail(e);
      return false;
    }
  }

  Future<void> _install({required bool auto}) async {
    _set(UpdateStep.installing);
    try {
      await _ch.invokeMethod('install', {'auto': auto});
    } catch (e) {
      _fail(e);
    }
  }
}
