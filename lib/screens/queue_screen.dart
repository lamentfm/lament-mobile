import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/now_playing.dart';
import '../core/theme.dart';
import '../models/track.dart';
import '../widgets/cover.dart';
import '../widgets/ui.dart';

/// Isi antrian.html "Layar antrian" sebagai sliver: dipakai di layar antrian dan langsung di bawah player.
/// [current] = tampilkan baris "Sedang diputar" (di player tidak perlu, lagunya sudah di atas).
List<Widget> queueSlivers(BuildContext context, {bool current = true}) {
    final u = context.u;
    final s = context.cs;
    final np = nowPlaying;
    final t = np.track!;
    final rest = np.tracks.sublist(np.index + 1);

    Widget sec(String title, {String? small, VoidCallback? onSmall}) => Padding(
          padding: EdgeInsets.only(top: 10 * u, bottom: 4 * u),
          child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(child: Text(title, style: AppTheme.sub(11 * u, color: s.onSurface))),
            if (small != null)
              GestureDetector(onTap: onSmall, child: Text(small, style: AppTheme.body(9 * u, color: s.secondary))),
          ]),
        );

    Widget qrow(Track t, Widget trailing, {Key? key, bool on = false}) => Padding(
          key: key,
          padding: EdgeInsets.symmetric(vertical: 5 * u),
          child: Row(children: [
            Cover(track: t, size: 30 * u),
            SizedBox(width: 8 * u),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppTheme.body(11 * u, color: on ? s.primary : s.onSurface, weight: FontWeight.w600)),
                Text(artistNames(t), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppTheme.body(9.5 * u, color: s.secondary)),
              ]),
            ),
            SizedBox(width: 8 * u),
            trailing,
          ]),
        );

    Widget grip(int i) => ReorderableDragStartListener(index: i, child: ic(context, LucideIcons.gripVertical, color: s.secondary));

    // .lift: baris yang sedang digeser diangkat.
    Widget lift(Widget child, int _, Animation<double> _) => Material(
          color: Colors.transparent,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 6 * u),
            decoration: BoxDecoration(
              color: s.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8 * u),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .6), offset: Offset(0, 8 * u), blurRadius: 18 * u, spreadRadius: -6 * u)],
            ),
            child: child,
          ),
        );

    return [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(14 * u, 6 * u, 14 * u, 0), // .pad atas 6
                  sliver: SliverList.list(children: [
                    if (current) ...[
                      sec('Sedang diputar'),
                      qrow(t, ic(context, LucideIcons.audioLines, color: s.primary), on: true),
                    ],
                    if (np.queue.isNotEmpty) sec('Berikutnya di antrian', small: 'Hapus', onSmall: np.clearQueue),
                  ]),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: 14 * u),
                  sliver: SliverReorderableList(
                    itemCount: np.queue.length,
                    proxyDecorator: lift,
                    onReorderItem: (a, b) {
                      final x = np.queue.removeAt(a);
                      np.queue.insert(b, x);
                      np.changed();
                    },
                    itemBuilder: (_, i) => qrow(np.queue[i], grip(i), key: ValueKey('q$i${np.queue[i].id}')),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: 14 * u),
                  sliver: SliverList.list(children: [if (rest.isNotEmpty) sec('Berikutnya dari ${np.source}')]),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: 14 * u),
                  sliver: SliverReorderableList(
                    itemCount: rest.length,
                    proxyDecorator: lift,
                    onReorderItem: (a, b) {
                      final l = [...np.tracks];
                      final x = l.removeAt(np.index + 1 + a);
                      l.insert(np.index + 1 + b, x);
                      np.tracks = l;
                      np.changed();
                    },
                    itemBuilder: (_, i) => qrow(rest[i], grip(i), key: ValueKey('r${rest[i].id}')),
                  ),
                ),
    ];
}

/// antrian.html "Layar antrian": Sedang diputar, Berikutnya di antrian, Berikutnya dari sumber.
class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    return Scaffold(
      body: ListenableBuilder(
        listenable: nowPlaying,
        builder: (_, _) {
          final np = nowPlaying;
          if (np.track == null) return const SizedBox();
          return Column(children: [
            statusGap(context),
            backRow(
              context,
              icon: LucideIcons.chevronDown,
              middle: Text('Antrian',
                  textAlign: TextAlign.center, style: AppTheme.body(11 * u, color: s.onSurface, weight: FontWeight.w600)),
              right: GestureDetector(
                  onTap: np.toggleShuffle,
                  child: ic(context, LucideIcons.shuffle, color: np.shuffle ? s.primary : s.secondary)),
            ),
            Expanded(
              child: CustomScrollView(slivers: queueSlivers(context)),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(14 * u, 6 * u, 14 * u, 16 * u + MediaQuery.paddingOf(context).bottom),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Putar otomatis lanjut dengan lagu serupa.', style: AppTheme.body(9 * u, color: s.secondary)),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
