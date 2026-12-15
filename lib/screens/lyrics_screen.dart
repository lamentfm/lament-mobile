import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../core/api_service.dart';
import '../core/now_playing.dart';
import '../core/theme.dart';
import '../providers/theme_provider.dart';
import '../widgets/cover.dart';
import '../widgets/ui.dart';

/// lirik.html "Lirik layar penuh": latar aksen 42% ke 18%, baris aktif penuh, lainnya redup 32%,
/// tap baris untuk lompat.
class LyricsScreen extends StatefulWidget {
  const LyricsScreen({super.key});

  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends State<LyricsScreen> {
  final _sc = ScrollController();
  var _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    activeLine.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow(jump: true));
  }

  @override
  void dispose() {
    activeLine.removeListener(_follow);
    _sc.dispose();
    super.dispose();
  }

  /// Baris aktif digeser ke ~30% tinggi area, dari posisi barisnya yang sebenarnya (baris terbungkus 2 baris ikut terhitung).
  void _follow({bool jump = false}) {
    final i = activeLine.value;
    final ctx = i >= 0 && i < _keys.length ? _keys[i].currentContext : null;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: .3,
      duration: jump ? Duration.zero : const Duration(milliseconds: 500),
      curve: const Cubic(.2, .8, .2, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    final scale = const [.85, 1.0, 1.2][context.watch<ThemeProvider>().lyricSize];
    return ListenableBuilder(
      listenable: nowPlaying,
      builder: (_, _) {
        final t = nowPlaying.track;
        if (t == null) return const Scaffold();
        final a = context.cs.primary; // warna cover lagu (TrackTheme)
        final loaded = lyricsOf(t);
        final lines = loaded ?? const <Lyric>[];
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(s.surface, a, .42)!, Color.lerp(s.surface, a, .18)!],
              ),
            ),
            child: Column(
              children: [
                statusGap(context),
                // .head: cover 32 | judul + artis | chevron-down; padding 6 14 10.
                Padding(
                  padding: EdgeInsets.fromLTRB(14 * u, 6 * u, 14 * u, 10 * u),
                  child: Row(
                    children: [
                      Cover(track: t, size: 32 * u),
                      SizedBox(width: 8 * u),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.body(11 * u, color: s.onSurface, weight: FontWeight.w600),
                            ),
                            Text(
                              artistNames(t),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.body(9.5 * u, color: s.onSurface.withValues(alpha: .7)),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(onTap: () => Navigator.pop(context), child: ic(context, LucideIcons.chevronDown)),
                    ],
                  ),
                ),
                Expanded(
                  child: lines.isEmpty
                      ? Center(
                          child: Text(
                            loaded != null
                                ? 'Lirik belum tersedia'
                                : lyricsFailed(t)
                                ? (ApiService().offline
                      ? 'Server Lament tidak terjangkau, lirik lagu ini belum tersimpan di HP'
                      : 'Lirik gagal dimuat, dicoba lagi sebentar lagi')
                                : 'Memuat lirik...',
                            style: AppTheme.ttl(14 * u, color: s.onSurface.withValues(alpha: .6)),
                          ),
                        )
                      : ClipRect(
                          child: ShaderMask(
                            // mask: transparan, #000 18%, #000 70%, transparan.
                            shaderCallback: (r) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0, .18, .70, 1],
                              colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
                            ).createShader(r),
                            blendMode: BlendMode.dstIn,
                            child: LayoutBuilder(
                              builder: (_, box) {
                                if (_keys.length != lines.length) _keys = [for (final _ in lines) GlobalKey()];
                                return SingleChildScrollView(
                                  controller: _sc,
                                  // Ruang atas/bawah supaya baris pertama dan terakhir juga bisa berada di posisi baris aktif.
                                  padding: EdgeInsets.fromLTRB(16 * u, box.maxHeight * .3, 16 * u, box.maxHeight * .6),
                                  child: ValueListenableBuilder<int>(
                                    valueListenable: activeLine,
                                    builder: (_, _, _) {
                                      final on = lineAt(t);
                                      return Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          for (var i = 0; i < lines.length; i++)
                                            GestureDetector(
                                              key: _keys[i],
                                              onTap: () => lines[i].t >= 0
                                                  ? nowPlaying.seekTo(Duration(milliseconds: lines[i].t))
                                                  : null,
                                              child: Padding(
                                                padding: EdgeInsets.only(bottom: 10 * u),
                                                child: AnimatedOpacity(
                                                  duration: const Duration(milliseconds: 400),
                                                  opacity: i == on ? 1 : .32,
                                                  child: Text(
                                                    lines[i].text,
                                                    style: AppTheme.ttl(
                                                      17 * u * scale,
                                                      color: s.onSurface,
                                                    ).copyWith(height: 1.2),
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                ),
                // .foot: seek, kontrol padding 0 24, big 38 berlatar tinta.
                Padding(
                  padding: EdgeInsets.fromLTRB(14 * u, 8 * u, 14 * u, 16 * u),
                  child: Column(
                    children: [
                      atPos((p) => Seek(value: p, onSeek: nowPlaying.seek)),
                      SizedBox(height: 10 * u),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24 * u),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            GestureDetector(onTap: nowPlaying.prev, child: ic(context, LucideIcons.skipBack, size: 19)),
                            big(
                              context,
                              size: 38,
                              bg: s.onSurface,
                              playing: nowPlaying.playing,
                              onTap: nowPlaying.toggle,
                            ),
                            GestureDetector(
                              onTap: nowPlaying.next,
                              child: ic(context, LucideIcons.skipForward, size: 19),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: MediaQuery.paddingOf(context).bottom),
              ],
            ),
          ),
        );
      },
    );
  }
}
