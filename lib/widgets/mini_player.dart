import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/now_playing.dart';
import '../core/theme.dart';
import '../core/panel.dart';
import 'cover.dart';
import 'ui.dart';

/// .mini (player.html "Menempel di atas navbar"): margin 0 8 6, padding 6, radius 12, latar s2,
/// cover 30 | judul | pause | skip-forward, garis progres 2 di bawah. Tap membuka Now Playing,
/// geser kiri lagu berikutnya.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    return ListenableBuilder(
      listenable: nowPlaying,
      builder: (_, _) {
        final t = nowPlaying.track;
        if (t == null) return const SizedBox.shrink();
        return GestureDetector(
          onTap: panel.open,
          // Geser ke atas: Now Playing ikut naik mengikuti jari.
          onVerticalDragUpdate: (d) => panel.drag(d.delta.dy),
          onVerticalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            // Ketukan yang jarinya bergeser sedikit (layar sensitif) terbaca sebagai geseran: tetap buka.
            if ((panel.c?.value ?? 0) < .02 && v.abs() < 300) return panel.open();
            panel.settle(v);
          },
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -200) return nowPlaying.next();
            if (v > 200) return nowPlaying.prev();
            panel.open(); // geser pelan/kecil = ketukan yang meleset

          },
          child: Container(
            margin: EdgeInsets.fromLTRB(8 * u, 0, 8 * u, 6 * u),
            padding: EdgeInsets.all(6 * u),
            decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(12 * u)),
            child: Stack(clipBehavior: Clip.none, children: [
              Row(children: [
                Cover(track: t, size: 30 * u),
                SizedBox(width: 8 * u),
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: AppTheme.body(11 * u, color: s.onSurface, weight: FontWeight.w600)),
                    Text(artistNames(t), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: AppTheme.body(9.5 * u, color: s.secondary)),
                  ]),
                ),
                SizedBox(width: 8 * u),
                GestureDetector(
                    onTap: nowPlaying.toggle,
                    child: ic(context, nowPlaying.playing ? LucideIcons.pause : LucideIcons.play)),
                SizedBox(width: 8 * u),
                GestureDetector(onTap: nowPlaying.next, child: ic(context, LucideIcons.skipForward)),
              ]),
              // .pr: left 10 right 10 bottom 2 (dari tepi .mini), tinggi 2.
              Positioned(
                left: 4 * u,
                right: 4 * u,
                bottom: -4 * u,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2 * u),
                  child: Container(
                    height: 2 * u,
                    color: s.onSurface.withValues(alpha: .15),
                    alignment: Alignment.centerLeft,
                    child: atPos((p) => FractionallySizedBox(widthFactor: p, child: Container(color: s.primary))),
                  ),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}
