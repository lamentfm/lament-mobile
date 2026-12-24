import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../core/api_service.dart';
import '../core/now_playing.dart';
import '../core/panel.dart';
import '../core/theme.dart';
import '../models/track.dart';
import '../providers/theme_provider.dart';
import '../widgets/cover.dart';
import '../widgets/track_sheet.dart';
import '../widgets/ui.dart';
import '../widgets/vinyl.dart';
import 'detail_screen.dart';
import 'lyrics_screen.dart';

/// Route naik dari bawah untuk lirik dan antrian.
Future<void> pushUp(BuildContext c, Widget page) => Navigator.push(
  c,
  PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, a, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: const Cubic(.2, .8, .2, 1))),
      child: child,
    ),
  ),
);

/// player.html, tiga keadaan dalam satu scroll (sambung-menyambung mengikuti jari, lalu menempel ke yang terdekat):
/// 1. "Now Playing: persegi atau piringan": cover 82%, judul + hati, seek, 5 kontrol.
/// 2. "Latar mengikuti warna cover": cover 70% di tengah, judul saja (13) di kiri bawah.
/// 3. "Kartu di bawah Now Playing": cover 46 + judul/artis sebaris, seek, 3 kontrol, lalu kartu lirik.
/// Latar = warna cover dicampur latar (TrackTheme). Tarik ke bawah dari keadaan 1 untuk mengecilkan ke mini player.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final _sc = ScrollController();
  double _from = 0; // offset saat scroll dimulai, untuk arah tempel

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    final mq = MediaQuery.of(context);
    final h = mq.size.height;
    final w = mq.size.width;
    final sg = mq.padding.top > 27 * u ? mq.padding.top : 27 * u;
    final vinyl = context.watch<ThemeProvider>().vinyl;
    const ts = AppTheme.textScale;
    double titleH(double size) => size * ts * 1.1 * u;
    double lineH(double size) => size * ts * 1.3 * u;

    // Keadaan 3 (paling kecil) menentukan tinggi minimum bagian atas.
    final y3 = sg + 6 * u;
    final seek3 = y3 + 50 * u;
    final ctrl3 = seek3 + 26 * u;
    final minE = ctrl3 + 40 * u * AppTheme.iconScale + 8 * u;
    final maxE = h - 26 * u; // kartu lirik mengintip di bawah sebagai tanda bisa di-scroll
    final range = maxE - minE;

    // Keadaan 1, diukur dari bawah: kontrol, waktu, seek, judul + artis, lalu cover di sisa ruang.
    final ctrl1 = maxE - 18 * u - 50 * u * AppTheme.iconScale;
    final seek1 = ctrl1 - 6 * u - lineH(9) - 26 * u;
    final title1 = seek1 - 6 * u - lineH(11) - titleH(16);
    final top1 = sg + 27 * u;
    final c1 = (.82 * w).clamp(0.0, title1 - 6 * u - top1 - 12 * u);
    final cy1 = top1 + (title1 - 6 * u - top1 - c1) / 2;
    // Keadaan 2.
    final e2 = maxE - range / 2;
    final title2 = e2 - 30 * u - titleH(16);
    final c2 = (.70 * w).clamp(0.0, title2 - 6 * u - sg - 12 * u);
    final cy2 = sg + (title2 - 6 * u - sg - c2) / 2;
    // Keadaan 3.
    final c3 = 46 * u;
    final title3 = y3 + (c3 - titleH(12) - lineH(9.5)) / 2;

    return ListenableBuilder(
      listenable: nowPlaying,
      builder: (_, _) {
        final t = nowPlaying.track;
        if (t == null) return const SizedBox.shrink();
        final np = nowPlaying;
        final playFg = s.brightness == Brightness.dark ? s.onSurface : s.surface; // ikon putih di kedua tema
        final bg = BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, .75],
            colors: [Color.lerp(s.surface, s.primary, .38)!, s.surface], // player.html .tinted
          ),
        );
        Widget ctrlIc(IconData i, VoidCallback f, {bool on = false}) => GestureDetector(
          onTap: f,
          child: ic(context, i, size: 19, color: on ? s.primary : null),
        );
        Widget fade(double o, Widget child) => IgnorePointer(
          ignoring: o < .5,
          child: Opacity(opacity: o.clamp(0.0, 1.0), child: child),
        );
        final artists = Wrap(
          children: [
            for (var i = 0; i < t.artists.length; i++)
              GestureDetector(
                onTap: () => openArtist(context, t.artists[i].name),
                child: Text(
                  '${t.artists[i].name}${i < t.artists.length - 1 ? ', ' : ''}',
                  maxLines: 1,
                  style: AppTheme.body(11 * u, color: s.secondary),
                ),
              ),
          ],
        );

        Widget head(double p) {
          final e = maxE - p * range;
          final a = (p / .5).clamp(0.0, 1.0);
          final b = ((p - .5) / .5).clamp(0.0, 1.0);
          double l3(double v1, double v2, double v3) => p < .5 ? v1 + (v2 - v1) * a : v2 + (v3 - v2) * b;
          final c = l3(c1, c2, c3);
          final tSize = l3(16, 16, 12); // tetap 16 dari keadaan 1 ke 2, baru mengecil di keadaan 3
          final tx = l3(14 * u, 14 * u, 14 * u + c3 + 10 * u);
          final ty = l3(title1, title2, title3);
          final tw = l3(w - 48 * u, w - 28 * u, w - tx - 14 * u);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: h,
                child: DecoratedBox(decoration: bg),
              ),
              Positioned(
                top: sg,
                left: 0,
                right: 0,
                child: fade(
                  1 - a * 2,
                  backRow(
                    context,
                    icon: LucideIcons.chevronDown,
                    onBack: panel.close,
                    middle: GestureDetector(
                      onTap: t.albumTitle == null ? null : () => openAlbum(context, t.albumTitle!),
                      child: Text(
                        t.albumTitle == null ? 'Dari ${np.source}' : 'Dari album ${t.albumTitle}',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.body(11 * u, color: s.secondary),
                      ),
                    ),
                    right: GestureDetector(
                      onTap: () => showTrackSheet(context, t),
                      child: ic(context, LucideIcons.ellipsis),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: l3((w - c1) / 2, (w - c2) / 2, 14 * u),
                top: l3(cy1, cy2, y3),
                width: c,
                height: c,
                child: GestureDetector(
                  // Di keadaan 3, tap cover kecil kembali ke player penuh.
                  onTap: b > .5
                      ? () => _sc.animateTo(
                          0,
                          duration: const Duration(milliseconds: 380),
                          curve: const Cubic(.2, .8, .2, 1),
                        )
                      : null,
                  child: vinyl
                      ? Spin(
                          on: np.playing,
                          child: Vinyl(size: c, label: s.primary, track: t),
                        )
                      : Cover(
                          track: t,
                          size: c,
                          decode: c1,
                          radius: l3(10, 10, 6) * u,
                          shadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: .7 * (1 - b)),
                              offset: Offset(0, 20 * u),
                              blurRadius: 40 * u,
                              spreadRadius: -16 * u,
                            ),
                          ],
                        ),
                ),
              ),
              Positioned(
                left: tx,
                top: ty,
                width: tw,
                child: Text(
                  t.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.ttl(tSize * u, color: s.onSurface),
                ),
              ),
              Positioned(
                left: tx,
                top: ty + titleH(tSize),
                width: tw,
                child: fade(p < .5 ? 1 - a * 2 : b * 2 - 1, artists),
              ),
              Positioned(right: 14 * u, top: title1 + 4 * u, child: fade(
                    1 - a * 2,
                    GestureDetector(onTap: () => addSimilar(context, t), child: ic(context, LucideIcons.radio)),
                  )),
              // Kontrol keadaan 1 menempel ke bawah lalu memudar.
              Positioned(
                left: 0,
                right: 0,
                top: seek1 + (e - maxE),
                child: fade(
                  1 - a * 2.5,
                  Column(
                    children: [
                      pad(
                        context,
                        top: 0,
                        atPos(
                          (p) => Column(
                            children: [
                              Seek(value: p, onSeek: np.seek),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(mmss((t.duration * p).round()), style: AppTheme.body(9 * u, color: s.secondary)),
                                  Text(mmss(t.duration), style: AppTheme.body(9 * u, color: s.secondary)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      pad(
                        context,
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ctrlIc(LucideIcons.shuffle, np.toggleShuffle, on: np.shuffle),
                            ctrlIc(LucideIcons.skipBack, np.prev),
                            big(context, playing: np.playing, fg: playFg, onTap: np.toggle),
                            ctrlIc(LucideIcons.skipForward, np.next),
                            ctrlIc(LucideIcons.repeat, np.toggleRepeat, on: np.repeat),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Kontrol keadaan 3: seek + mundur, putar 40, maju.
              Positioned(
                left: 0,
                right: 0,
                top: seek3,
                child: fade(
                  (b - .4) / .6,
                  Column(
                    children: [
                      pad(context, top: 0, bottom: 0, atPos((p) => Seek(value: p, onSeek: np.seek))),
                      pad(
                        context,
                        top: 0,
                        bottom: 0,
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ctrlIc(LucideIcons.skipBack, np.prev),
                            big(context, size: 40, playing: np.playing, fg: playFg, onTap: np.toggle),
                            ctrlIc(LucideIcons.skipForward, np.next),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        return Material(
          child: DecoratedBox(
            decoration: bg,
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                final v = panel.c?.value ?? 1;
                if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
                  // Tarik ke bawah di keadaan 1: kartu ikut turun mengikuti jari.
                  panel.drag(-n.overscroll);
                } else if (n is ScrollStartNotification) {
                  _from = _sc.offset;
                } else if (n is ScrollEndNotification) {
                  if (v > 0 && v < 1) {
                    panel.settle(n.dragDetails?.primaryVelocity ?? 0);
                  } else if (v == 1) {
                    // Menempel ke keadaan 1, 2, atau 3. Geser sedikit (15% satu tahap) sudah pindah ke tahap berikutnya
                    // searah jari; geser kencang bisa langsung melewati satu tahap.
                    final o = _sc.offset;
                    if (o > 0 && o < range) {
                      final step = o / (range / 2);
                      final i = (o > _from ? (step - .15).ceil() : (step + .15).floor()).clamp(0, 2);
                      final to = i * range / 2;
                      if ((to - o).abs() > 1) {
                        Future.microtask(
                          () => _sc.animateTo(
                            to,
                            duration: const Duration(milliseconds: 300),
                            curve: const Cubic(.2, .8, .2, 1),
                          ),
                        );
                      }
                    }
                  }
                }
                return false;
              },
              child: CustomScrollView(
                controller: _sc,
                physics: const ClampingScrollPhysics(),
                slivers: [
                  SliverPersistentHeader(pinned: true, delegate: _Head(minE, maxE, head)),
                  SliverToBoxAdapter(
                    // Tinggi tetap h - minE: keadaan 3 bisa dicapai, dan panjang scroll tidak berubah saat kartu tumbuh.
                    child: SizedBox(
                      height: h - minE,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: EdgeInsets.only(top: 6 * u),
                          child: AnimatedBuilder(
                            animation: _sc,
                            builder: (_, _) {
                              // Keadaan 1-2: satu baris lirik (tinggi 2 baris: lirik panjang turun ke baris kedua). Keadaan 2 -> 3: memanjang sampai bawah layar.
                              final p = _sc.hasClients ? (_sc.offset / range).clamp(0.0, 1.0) : 0.0;
                              final b = ((p - .5) / .5).clamp(0.0, 1.0);
                              final full = h - minE - 6 * u - 14 * u - mq.padding.bottom;
                              final one = (20 * u + 2 * _lineH(u) + 6 * u + 7.5 * AppTheme.textScale * 1.4 * u).clamp(
                                0.0,
                                full,
                              );
                              return _LyricCard(track: t, height: one + (full - one) * b, compact: b == 0);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// player.html .lycard: latar aksen 55% + latar, radius 12, padding 10, Space Grotesk 600 11.5/1.35, baris lain redup .45.
}

class _Head extends SliverPersistentHeaderDelegate {
  _Head(this.minExtent, this.maxExtent, this.child);
  @override
  final double minExtent;
  @override
  final double maxExtent;
  final Widget Function(double p) child;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      child((shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0));

  @override
  bool shouldRebuild(_Head old) => true;
}

/// Tinggi satu baris lirik di kartu (AppTheme.sub 11.5, height 1.35).
double _lineH(double u) => 11.5 * AppTheme.textScale * 1.35 * u;

/// Kartu lirik di player. [compact] (keadaan 1-2): hanya baris yang sedang dinyanyikan. Saat memanjang:
/// baris sebelum yang aktif di atas, lalu baris aktif (penuh) dan berikutnya (redup) sebanyak yang muat.
class _LyricCard extends StatefulWidget {
  const _LyricCard({required this.track, required this.height, required this.compact});
  final Track track;
  final double height;
  final bool compact;

  @override
  State<_LyricCard> createState() => _LyricCardState();
}

class _LyricCardState extends State<_LyricCard> {
  final _lc = ScrollController();
  final _col = GlobalKey();
  var _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    activeLine.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow(jump: true));
  }

  @override
  void didUpdateWidget(_LyricCard old) {
    super.didUpdateWidget(old);
    if (old.track.id != widget.track.id) WidgetsBinding.instance.addPostFrameCallback((_) => _follow(jump: true));
  }

  @override
  void dispose() {
    activeLine.removeListener(_follow);
    _lc.dispose();
    super.dispose();
  }

  /// Gulung isi kartu supaya baris sebelum yang aktif berada di paling atas (posisi asli, baris terbungkus ikut).
  void _follow({bool jump = false}) {
    if (!mounted || _keys.isEmpty || !_lc.hasClients) return;
    final i = (activeLine.value - 1).clamp(0, _keys.length - 1);
    final line = _keys[i].currentContext?.findRenderObject() as RenderBox?;
    final col = _col.currentContext?.findRenderObject();
    if (line == null || col == null) return;
    final to = line.localToGlobal(Offset.zero, ancestor: col).dy.clamp(0.0, _lc.position.maxScrollExtent);
    if (jump) {
      _lc.jumpTo(to);
    } else {
      _lc.animateTo(to, duration: const Duration(milliseconds: 400), curve: const Cubic(.2, .8, .2, 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    final t = widget.track;
    final loaded = lyricsOf(t);
    final lines = loaded ?? const <Lyric>[];
    final style = AppTheme.sub(11.5 * u, color: s.onSurface).copyWith(height: 1.35);
    if (_keys.length != lines.length) {
      _keys = [for (final _ in lines) GlobalKey()];
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow(jump: true));
    }
    return GestureDetector(
      onTap: () => pushUp(context, const TrackTheme(tint: true, child: LyricsScreen())),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 14 * u),
        padding: EdgeInsets.all(10 * u),
        width: double.infinity,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(s.surface, s.primary, .55),
          borderRadius: BorderRadius.circular(12 * u),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: lines.isEmpty
                  ? Text(
                      loaded != null
                          ? 'Lirik belum tersedia untuk lagu ini'
                          : lyricsFailed(t)
                          ? (ApiService().offline
                      ? 'Server Lament tidak terjangkau, lirik lagu ini belum tersimpan di HP'
                      : 'Lirik gagal dimuat, dicoba lagi sebentar lagi')
                          : 'Memuat lirik...',
                      style: style,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    )
                  : widget.compact
                  ? ValueListenableBuilder<int>(
                      valueListenable: activeLine,
                      builder: (_, _, _) {
                        final on = lineAt(t);
                        return AnimatedOpacity(
                          opacity: on < 0 ? .45 : 1,
                          duration: const Duration(milliseconds: 250),
                          child: Text(lines[on < 0 ? 0 : on].text, style: style, maxLines: 2, overflow: TextOverflow.ellipsis),
                        );
                      },
                    )
                  : SingleChildScrollView(
                      controller: _lc,
                      physics: const NeverScrollableScrollPhysics(),
                      child: ValueListenableBuilder<int>(
                        valueListenable: activeLine,
                        builder: (_, _, _) {
                          final on = lineAt(t);
                          return Column(
                            key: _col,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < lines.length; i++)
                                AnimatedOpacity(
                                  key: _keys[i],
                                  opacity: i == on ? 1 : .45,
                                  duration: const Duration(milliseconds: 250),
                                  child: Text(lines[i].text, style: style),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
            ),
            if (lines.isNotEmpty) ...[
              SizedBox(height: 6 * u),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '- Lihat semua',
                  style: AppTheme.body(7.5 * u, color: s.onSurface.withValues(alpha: .6), weight: FontWeight.w500),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
