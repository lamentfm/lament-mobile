import 'dart:async';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../core/api_service.dart' show artistPhoto, artistPhotos, lyricsOf;
import '../core/now_playing.dart';
import '../core/theme.dart';
import '../models/track.dart';

/// .k1 .. .k8 dari style.css (linear-gradient 140deg).
const kColors = [
  [Color(0xFFD4847A), Color(0xFFA8564E)], // k1
  [Color(0xFFE2C39B), Color(0xFFB98B5E)], // k2
  [Color(0xFF6F8396), Color(0xFF44566A)], // k3
  [Color(0xFF3A3A42), Color(0xFF1F1F25)], // k4
  [Color(0xFFB56A52), Color(0xFF7C3F30)], // k5
  [Color(0xFF9AA6B2), Color(0xFF6C7A88)], // k6
  [Color(0xFFECD9C6), Color(0xFFCDAE90)], // k7
  [Color(0xFF8C5A56), Color(0xFF5A3533)], // k8
];

/// Warna pengganti sebuah lagu: id data dummy "k5-..." memakai k5, id lain di-hash.
int kIndex(String id) {
  final m = RegExp(r'^k(\d)-').firstMatch(id);
  return m != null ? int.parse(m[1]!) - 1 : id.hashCode.abs() % kColors.length;
}

/// Warna pengganti (stop pertama k) bila lagu tidak punya gambar cover.
Color trackAccent(Track t) => kColors[kIndex(t.id)][0];

/// Cache cover di HP. Bawaan cached_network_image cuma 200 file: 498 lagu x 3 ukuran langsung saling
/// menggusur, jadi cover yang sudah pernah tampil diunduh ulang. Gambar ber-?v= tidak berubah isinya.
/// CDN mengirim max-age 4 jam, jadi tanpa [_Versioned] tiap cover dicek ulang ke server setelah 4 jam.
final coverCache = CacheManager(Config('covers',
    maxNrOfCacheObjects: 3000, stalePeriod: const Duration(days: 365), fileService: _Versioned()));

/// URL cover memuat ?v=: isinya tidak pernah berubah, cover baru = URL baru. Jadi berlaku 1 tahun.
class _Versioned extends HttpFileService {
  @override
  Future<FileServiceResponse> get(String url, {Map<String, String>? headers}) async =>
      _YearLong(await super.get(url, headers: headers));
}

class _YearLong implements FileServiceResponse {
  _YearLong(this._r);
  final FileServiceResponse _r;
  @override
  Stream<List<int>> get content => _r.content;
  @override
  int? get contentLength => _r.contentLength;
  @override
  int get statusCode => _r.statusCode;
  @override
  DateTime get validTill => DateTime.now().add(const Duration(days: 365));
  @override
  String? get eTag => _r.eTag;
  @override
  String get fileExtension => _r.fileExtension;
}

ImageProvider coverImage(String url) => CachedNetworkImageProvider(url, cacheManager: coverCache);

final _tints = <String, Color>{};
final _pending = <String>{};

/// Warna dominan cover lagu (player.html "Latar mengikuti warna cover"): cover biru = latar biru.
/// Dihitung sekali per lagu dari gambar kecil lalu di-cache. Selama belum selesai, atau tanpa gambar,
/// pakai warna gradasi k. [onReady] dipanggil saat warna jadi.
Color tintOf(Track t, Brightness b, {VoidCallback? onReady}) {
  if (t.coverUrl.isEmpty) return trackAccent(t);
  final hit = _tints[t.id];
  if (hit != null) return hit;
  if (_pending.add(t.id)) {
    dominantColor(coverImage(t.coverThumb ?? t.coverUrl)).then((c) {
      // Cover abu/pucat atau gagal dibaca: terakota (player.html), disimpan supaya tidak dihitung ulang terus.
      _tints[t.id] = c ?? AppTheme.accent(b);
      if (c != null) onReady?.call();
    });
  }
  return AppTheme.accent(b);
}

/// Warna cover (dikecilkan ke 24x24) untuk latar player, lihat [pickTint].
Future<Color?> dominantColor(ImageProvider provider) async {
  final done = Completer<ImageInfo?>();
  final stream = ResizeImage(provider, width: 24, height: 24).resolve(ImageConfiguration.empty);
  late final ImageStreamListener l;
  l = ImageStreamListener((info, _) => done.complete(info), onError: (_, _) => done.complete(null));
  stream.addListener(l);
  final info = await done.future;
  stream.removeListener(l);
  final data = await info?.image.toByteData();
  return data == null ? null : pickTint(data);
}

/// Rona paling kuat dari piksel RGBA. Abu, putih, dan hitam tidak ikut memilih (cover biru berlatar putih
/// tetap biru); piksel dikelompokkan per 15 derajat rona supaya gradasi satu warna jadi satu kelompok.
/// null bila bagian berwarna terlalu sedikit (cover hitam putih: terakota). Kecerahan dijaga 35-70%
/// supaya tombol dan teks di atasnya tetap terbaca.
Color? pickTint(ByteData data) {
  final weight = List.filled(24, .0), sum = List.generate(24, (_) => [0, 0, 0, 0]);
  var n = 0;
  for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
    if (data.getUint8(i + 3) < 128) continue;
    n++;
    final r = data.getUint8(i), g = data.getUint8(i + 1), b = data.getUint8(i + 2);
    final hsv = HSVColor.fromColor(Color.fromARGB(255, r, g, b));
    if (hsv.saturation < .2 || hsv.value < .15) continue;
    final k = hsv.hue ~/ 15 % 24;
    weight[k] += hsv.saturation;
    sum[k][0] += r;
    sum[k][1] += g;
    sum[k][2] += b;
    sum[k][3]++;
  }
  var top = 0;
  for (var k = 1; k < 24; k++) {
    if (weight[k] > weight[top]) top = k;
  }
  if (n == 0 || weight[top] < n * .03) return null;
  final s = sum[top];
  final hsl = HSLColor.fromColor(Color.fromARGB(255, s[0] ~/ s[3], s[1] ~/ s[3], s[2] ~/ s[3]));
  return hsl.withLightness(hsl.lightness.clamp(.35, .7)).toColor();
}

LinearGradient kGradient(int k) => LinearGradient(
      begin: const Alignment(-.64, -1),
      end: const Alignment(.64, 1),
      colors: kColors[k % kColors.length],
    );

String artistNames(Track t) => t.artists.map((a) => a.name).join(', ');

String mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// .cv: sampul. Gambar dari API, gradasi k bila kosong atau gagal.
class Cover extends StatelessWidget {
  const Cover({
    super.key,
    required this.track,
    required this.size,
    this.decode,
    this.radius,
    this.round = false,
    this.shadow,
    this.artist,
    this.thumb = false,
  });
  final Track track;

  /// Label kecil (piringan): selalu varian small, gambar yang sama dengan tintOf, jadi sekali unduh.
  final bool thumb;

  /// Wajah artis: foto asli artis bila ada, cover [track] hanya cadangan.
  final String? artist;
  final double size;

  /// Ukuran decode tetap untuk cover yang ukurannya beranimasi (player saat di-drag). Tanpa ini tiap frame
  /// jadi gambar baru dan gradasi pengganti berkedip selama decode.
  final double? decode;
  final double? radius;
  final bool round;
  final List<BoxShadow>? shadow;

  /// Varian CDN terkecil yang masih tajam: small 64, medium 300, large 640 (ukuran asli di R2).
  static String url(Track t, int px) {
    if (saveData) px = px.clamp(0, 300); // Hemat data: paling besar ukuran sedang (~9 KB)
    final s = t.coverThumb;
    if (s == null || !s.contains('_small.webp')) return px > 200 ? t.coverUrl : s ?? t.coverUrl;
    return px <= 64 ? s : px <= 300 ? s.replaceFirst('_small.webp', '_medium.webp') : t.coverUrl;
  }

  /// Varian CDN di-decode seukuran aslinya: satu URL = satu entri cache memori, jadi cover yang sama di
  /// list dan sheet aksi tampil langsung tanpa decode ulang.
  static int? _native(String u) => u.contains('_small.webp') ? 64 : u.contains('_medium.webp') ? 300 : u.contains('_large.webp') ? 640 : null;

  @override
  Widget build(BuildContext context) => artist == null
      ? _image(context)
      : ValueListenableBuilder(valueListenable: artistPhotos, builder: (_, _, _) => _image(context));

  Widget _image(BuildContext context) {
    final grad = DecoratedBox(decoration: BoxDecoration(gradient: kGradient(kIndex(track.id))));
    // size: double.infinity (header artis) = selebar layar; tanpa ini .round() melempar error dan cover jadi kotak abu.
    final d = decode ?? size;
    final px = ((d.isFinite ? d : MediaQuery.sizeOf(context).width) * MediaQuery.devicePixelRatioOf(context)).round();
    final u = (artist == null ? null : artistPhoto(artist!, px)) ?? url(track, thumb ? 64 : px);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(radius ?? 6 * context.u),
        boxShadow: shadow,
        color: context.cs.surfaceContainerHigh, // gambar muncul pelan dari warna ini, bukan dari latar halaman
      ),
      child: u.isEmpty
          ? grad
          : Image(
              // Disimpan di HP (tidak diunduh ulang tiap buka app), di-decode seukuran tampil.
              image: ResizeImage.resizeIfNeeded(_native(u) ?? px, null, coverImage(u)),
              fit: BoxFit.cover,
              // Dari cache memori: langsung. Selama diunduh/di-decode: kilau loading (img[loading=lazy] di web),
              // lalu gambar tajam muncul pelan 300 ms. Bukan thumb kecil yang diperbesar (buram lalu tajam).
              frameBuilder: (_, child, frame, sync) => sync
                  ? child
                  : frame == null
                  ? const _Shimmer()
                  : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 300),
                      builder: (_, v, c) => Opacity(opacity: v, child: c),
                      child: child,
                    ),
              errorBuilder: (_, _, _) => grad),
    );
  }
}

/// Aksen app mengikuti cover lagu yang sedang diputar (terakota hanya sebelum ada lagu).
/// Dipasang di MaterialApp.builder supaya player, lirik, antrian, dan sheet ikut.
class TrackTheme extends StatelessWidget {
  const TrackTheme({super.key, required this.child, this.tint = false, this.of});
  final Widget child;

  /// Lagu sumber warna; null = lagu yang sedang diputar. Halaman album/artis memakai lagu pertamanya.
  final Track? of;

  /// true: aksen [child] = warna cover (hanya Now Playing dan lirik, player.html). false (akar app): hanya
  /// mengambil lirik + cover lagu berikutnya di latar, aksen tetap terakota dan app tidak dibangun ulang.
  final bool tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: nowPlaying,
      builder: (_, _) {
        final t = of ?? nowPlaying.track;
        if (!tint) {
          // Lagu sekarang: lirik + cover besar diunduh sebelum player dibuka, jadi player tidak menunggu.
          if (t != null) _prefetch(t, theme.brightness);
          final n = nowPlaying.upNext;
          if (n != null) _prefetch(n, theme.brightness);
          return child;
        }
        final cover = t == null ? theme.colorScheme.primary : tintOf(t, theme.brightness, onReady: nowPlaying.changed);
        return TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: cover),
          duration: const Duration(milliseconds: 400), // player.html: transisi warna 400 ms
          builder: (_, c, _) =>
              Theme(data: theme.copyWith(colorScheme: theme.colorScheme.copyWith(primary: c)), child: child),
        );
      },
    );
  }
}

final _prefetched = <String>{};

/// Lagu berikutnya disiapkan sebelum diputar: warna cover, lirik, dan cover besar (player) sudah ada
/// di HP saat Next ditekan, jadi tidak ada jeda atau warna sementara.
/// Kilau loading seperti img[loading=lazy] di web: pita terang (s2 ke s3) bergeser terus selama 1,5 dtk.
/// Hanya ada selama gambar belum tampil, jadi tidak ada animasi yang terus jalan di bawah cover.
class _Shimmer extends StatefulWidget {
  const _Shimmer();

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = context.cs.surfaceContainerHigh;
    final b = Color.lerp(a, context.cs.onSurface, .07)!;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: const Alignment(-1, -.3),
            end: const Alignment(1, .3),
            colors: [a, b, a],
            stops: const [.4, .5, .6],
            transform: _Slide(_c.value),
          ),
        ),
      ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.v);
  final double v;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (v * 2 - 1), 0, 0);
}

void _prefetch(Track n, Brightness b) {
  if (!_prefetched.add(n.id)) return;
  tintOf(n, b);
  lyricsOf(n);
  if (n.coverUrl.isNotEmpty && !saveData) coverCache.getSingleFile(n.coverUrl).ignore();
}

/// Teks dengan bagian yang cocok dengan [query] berwarna aksen (.hit).
Widget hitText(String text, String query, TextStyle style, Color accent) {
  final i = query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
  return Text.rich(
    i < 0
        ? TextSpan(text: text)
        : TextSpan(children: [
            TextSpan(text: text.substring(0, i)),
            TextSpan(text: text.substring(i, i + query.length), style: TextStyle(color: accent)),
            TextSpan(text: text.substring(i + query.length)),
          ]),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  );
}

/// .tr: cover 30 | judul (.t) + keterangan (.a) | [trailing], gap 8, padding 5 0.
class TrackRow extends StatelessWidget {
  const TrackRow({
    super.key,
    required this.track,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.query = '',
    this.on = false,
    this.round = false,
    this.artist,
    this.onLongPress,
  });
  final Track track;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? subtitle;
  final Widget? trailing;
  final String query;
  final bool on;
  final bool round;

  /// Baris artis: tampilkan foto artis ini, bukan cover [track].
  final String? artist;

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 5 * u),
        child: Row(children: [
          Cover(track: track, size: 30 * u, round: round, artist: artist),
          SizedBox(width: 8 * u),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              hitText(track.title, query, AppTheme.body(11 * u, color: on ? s.primary : s.onSurface, weight: FontWeight.w600),
                  s.primary),
              hitText(subtitle ?? artistNames(track), query, AppTheme.body(9.5 * u, color: s.secondary), s.primary),
            ]),
          ),
          if (trailing != null) ...[SizedBox(width: 8 * u), trailing!],
        ]),
      ),
    );
  }
}

/// .d: durasi di ujung baris.
Widget durationText(BuildContext context, Track t) =>
    Text(mmss(t.duration), style: AppTheme.body(9.5 * context.u, color: context.cs.secondary));
