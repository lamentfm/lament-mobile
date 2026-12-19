import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/now_playing.dart';
import '../../core/theme.dart';
import '../../models/track.dart';
import '../../widgets/cover.dart';
import '../../widgets/track_sheet.dart';
import '../../widgets/ui.dart';
import '../settings_screen.dart';

/// Benih acak sekali per app dibuka: pilihan cepat berganti tiap buka, tetap selama app terbuka.
final _launch = Random().nextInt(1 << 30);

/// Benih harian: Trending berganti tiap tengah malam, sama sepanjang hari.
int _daySeed() {
  final d = DateTime.now();
  return d.year * 10000 + d.month * 100 + d.day;
}

String greeting() {
  final h = DateTime.now().hour;
  if (h < 11) return 'Selamat pagi';
  if (h < 15) return 'Selamat siang';
  if (h < 18) return 'Selamat sore';
  return 'Selamat malam';
}

/// home.html hero: sapaan + pengaturan, banner lagu terakhir, pilihan cepat acak, rak Trending harian.
class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.tracks, required this.onRefresh, required this.onSeeAll});
  final List<Track> tracks;
  final Future<void> Function() onRefresh;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    // Diacak di HP (tanpa request tambahan), bukan lagu teratas = lagu yang terakhir masuk katalog.
    final quick = ([...tracks]..shuffle(Random(_launch + 1))).take(6).toList();
    final trending = ([...tracks]..shuffle(Random(_daySeed()))).take(15).toList();
    final w = (194 - 16) / 3 * u; // .hs: tiga cover mengisi lebar konten

    // Jarak status bar di luar daftar: isi yang digulir tidak naik menabrak jam dan ikon HP.
    return Column(
      children: [
        statusGap(context),
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            color: s.primary,
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                pad(
                  context,
                  Row(
                    children: [
                      Expanded(child: ttl(context, greeting())),
                      GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                        child: ic(context, LucideIcons.settings),
                      ),
                    ],
                  ),
                ),
                pad(context, ListenableBuilder(listenable: nowPlaying, builder: (_, _) => _banner(context))),
                pad(
                  context,
                  Wrap(
                    spacing: 6 * u,
                    runSpacing: 6 * u,
                    children: [
                      for (final t in quick)
                        GestureDetector(
                          onTap: () => nowPlaying.play(tracks, tracks.indexOf(t)),
                          onLongPress: () => showTrackSheet(context, t),
                          child: Container(
                            width: 94 * u,
                            height: 30 * u,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: s.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(6 * u),
                            ),
                            child: Row(
                              children: [
                                Cover(track: t, size: 30 * u, radius: 0),
                                SizedBox(width: 6 * u),
                                Expanded(
                                  child: Text(
                                    t.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.body(9.5 * u, color: s.onSurface, weight: FontWeight.w600),
                                  ),
                                ),
                                SizedBox(width: 6 * u), // padding kanan = jarak cover-teks
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (trending.isNotEmpty) ...[
                  pad(context, sub(context, 'Trending minggu ini', small: 'Lihat semua', onSmall: onSeeAll)),
                  SizedBox(
                    height: w + 3 * u + 9 * 1.3 * u + 12 * u + 2 * u, // +2: kelonggaran pembulatan tinggi teks
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.fromLTRB(14 * u, 6 * u, 14 * u, 6 * u),
                      itemCount: trending.length,
                      separatorBuilder: (_, _) => SizedBox(width: 8 * u),
                      itemBuilder: (_, i) => GestureDetector(
                        onTap: () => nowPlaying.play(trending, i, source: 'Trending'),
                        onLongPress: () => showTrackSheet(context, trending[i]),
                        child: SizedBox(
                          width: w,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Cover(track: trending[i], size: w),
                              SizedBox(height: 3 * u),
                              Text(
                                trending[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.body(9 * u, color: s.onSurface, weight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                SizedBox(height: 12 * u),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Banner 16:9: lagu yang sedang/terakhir diputar ("Lanjutkan"), atau lagu acak pertama setelah install
  /// ("Untukmu", lihat NowPlaying.seed). Tap = putar/jeda di posisi terakhir.
  Widget _banner(BuildContext context) {
    final u = context.u;
    final t = nowPlaying.track;
    if (t == null) return const SizedBox();
    final white = Colors.white.withValues(alpha: .8);
    return GestureDetector(
      onTap: nowPlaying.toggle,
      onLongPress: () => showTrackSheet(context, t),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12 * u),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Cover(track: t, size: 194 * u, radius: 0),
              if (t.coverUrl.isNotEmpty)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      // Atas bening, gelap di bawah tempat teks: judul tetap terbaca di cover terang.
                      stops: [.3, .65, 1],
                      colors: [Colors.transparent, Color(0x73000000), Color(0xD9000000)],
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.all(10 * u),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (nowPlaying.playCounts[t.id] ?? 0) > 0 ? 'Lanjutkan' : 'Untukmu',
                            style: AppTheme.body(9 * u, color: white),
                          ),
                          Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.body(12.5 * u, color: Colors.white, weight: FontWeight.w600),
                          ),
                          atPos(
                            (p) => Text(
                              '${artistNames(t)} · sisa ${mmss((t.duration * (1 - p)).round())}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.body(9.5 * u, color: white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 30 * u,
                      height: 30 * u,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Icon(
                        nowPlaying.playing ? LucideIcons.pause : LucideIcons.play,
                        size: 15 * u * AppTheme.iconScale,
                        color: const Color(0xFF1A1214),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// kondisi.html "Skeleton Home": bentuk yang sama dengan Home, berkilau 1.4s.
class HomeSkeleton extends StatefulWidget {
  const HomeSkeleton({super.key});

  @override
  State<HomeSkeleton> createState() => _HomeSkeletonState();
}

class _HomeSkeletonState extends State<HomeSkeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    Widget sk({double? w, double? h, double r = 6}) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(r * u)),
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        statusGap(context),
        pad(context, sk(w: 194 * .55 * u, h: 16 * u)),
        pad(context, AspectRatio(aspectRatio: 16 / 9, child: sk(r: 12))),
        pad(
          context,
          Wrap(
            spacing: 6 * u,
            runSpacing: 6 * u,
            children: [for (var i = 0; i < 4; i++) sk(w: 94 * u, h: 30 * u)],
          ),
        ),
        pad(context, sk(w: 194 * .35 * u, h: 10 * u)),
        pad(
          context,
          Row(
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: EdgeInsets.only(right: 8 * u),
                  child: sk(w: 60 * u, h: 60 * u),
                ),
            ],
          ),
        ),
      ],
    );
    if (MediaQuery.disableAnimationsOf(context)) return body;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) => LinearGradient(
          colors: [Colors.transparent, s.onSurface.withValues(alpha: .07), Colors.transparent],
          transform: _Slide(_c.value * 2 - 1),
        ).createShader(r),
        child: child,
      ),
      child: body,
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.x);
  final double x;
  @override
  Matrix4 transform(Rect b, {TextDirection? textDirection}) => Matrix4.translationValues(b.width * x, 0, 0);
}
