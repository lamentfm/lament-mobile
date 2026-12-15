import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_service.dart';
import '../core/config.dart';
import '../core/now_playing.dart';
import '../core/theme.dart';
import '../models/track.dart';
import '../screens/detail_screen.dart';
import 'cover.dart';
import 'ui.dart';

/// antrian.html "Bottom sheet aksi lagu": dim .5, sheet radius 18, grab, kepala, daftar aksi.
/// Aksi dijalankan setelah sheet tertutup.
void _sheet(BuildContext context, Widget Function(BuildContext sc) head, List<(IconData, String, VoidCallback)> items) {
  final u = context.u;
  showModalBottomSheet(
    useRootNavigator: true, // di atas navbar, bukan di dalam area tab
    isScrollControlled: true,
    context: context,
    barrierColor: Colors.black.withValues(alpha: .5),
    backgroundColor: context.cs.surfaceContainer,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18 * u))),
    builder: (sc) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(14 * u, 8 * u, 14 * u, 18 * u),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30 * u,
              height: 4 * u,
              margin: EdgeInsets.only(bottom: 10 * u),
              decoration: BoxDecoration(
                color: sc.cs.secondary.withValues(alpha: .5),
                borderRadius: BorderRadius.circular(4 * u),
              ),
            ),
            Container(
              padding: EdgeInsets.only(bottom: 10 * u),
              margin: EdgeInsets.only(bottom: 4 * u),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: sc.cs.onSurface.withValues(alpha: .1))),
              ),
              child: head(sc),
            ),
            for (final (i, label, run) in items)
              InkWell(
                onTap: () {
                  Navigator.pop(sc);
                  run();
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8 * u),
                  child: Row(
                    children: [
                      ic(sc, i, color: sc.cs.secondary),
                      SizedBox(width: 12 * u),
                      Text(label, style: AppTheme.body(11 * u, color: sc.cs.onSurface)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Widget _head(BuildContext sc, String title, String sub, {Widget? leading}) {
  final u = sc.u;
  return Row(
    children: [
      if (leading != null) ...[leading, SizedBox(width: 10 * u)],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(11 * u, color: sc.cs.onSurface, weight: FontWeight.w600)),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.body(9.5 * u, color: sc.cs.secondary)),
          ],
        ),
      ),
    ],
  );
}

/// Link web untuk lagu [t]: halaman artis pertamanya (web belum punya halaman per lagu).
String shareLink(Track t) =>
    '${t.title} · ${artistNames(t)}\n$webUrl/artist/${Uri.encodeComponent(t.artists.first.id)}';

void showTrackSheet(BuildContext context, Track t) => _sheet(
      context,
      (sc) => _head(sc, t.title, artistNames(t), leading: Cover(track: t, size: 40 * sc.u)),
      [
        (LucideIcons.listStart, 'Putar berikutnya', () {
          nowPlaying.playNext(t);
          snack(context, 'Diputar berikutnya');
        }),
        (LucideIcons.listEnd, 'Tambah ke antrian', () {
          nowPlaying.addToQueue(t);
          snack(context, 'Ditambahkan ke antrian');
        }),
        (LucideIcons.radio, 'Tambah lagu mirip ke antrian', () => addSimilar(context, t)),
        (LucideIcons.disc3, 'Buka album', () => openAlbum(context, t.albumTitle ?? t.title)),
        (LucideIcons.userRound, 'Buka artis', () => openArtist(context, t.artists.first.name)),
        if (t.artists.isNotEmpty) (LucideIcons.share2, 'Bagikan', () => shareText(shareLink(t))),
      ],
    );

/// Tombol ... di header album dan genre: aksi untuk seluruh daftar [tracks].
void showListSheet(BuildContext context, String title, List<Track> tracks) => _sheet(
      context,
      (sc) => _head(sc, title, '${tracks.length} lagu'),
      [
        (LucideIcons.shuffle, 'Putar acak', () {
          if (!nowPlaying.shuffle) nowPlaying.toggleShuffle();
          nowPlaying.play(tracks, Random().nextInt(tracks.length), source: title);
        }),
        (LucideIcons.listEnd, 'Tambah semua ke antrian', () {
          nowPlaying.queue.addAll(tracks);
          nowPlaying.changed();
          snack(context, '${tracks.length} lagu ditambahkan ke antrian');
        }),
        if (tracks.isNotEmpty && tracks.first.artists.isNotEmpty)
          (LucideIcons.share2, 'Bagikan', () => shareText('$title\n$webUrl/artist/${Uri.encodeComponent(tracks.first.artists.first.id)}')),
      ],
    );

/// [queueSimilar] lalu kabari lewat snack.
Future<void> addSimilar(BuildContext c, Track t) async {
  final n = await queueSimilar(t);
  if (c.mounted) snack(c, n > 0 ? '$n lagu mirip ditambahkan ke antrian' : 'Belum ada lagu mirip');
}
