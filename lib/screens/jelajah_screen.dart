import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/now_playing.dart';
import '../core/theme.dart';
import '../models/track.dart';
import '../widgets/cover.dart';
import '../widgets/ui.dart';
import '../widgets/track_sheet.dart';
import '../widgets/vinyl.dart';

/// home.html "Jelajah ala piringan": daftar menggulung, jarak 50, item di tengah berlatar pil + tombol Putar.
/// Item ke-k: geser kanan k²·8, putar -5°·k, redup 25% per langkah (persis rumus .wheel .it).
class JelajahScreen extends StatefulWidget {
  const JelajahScreen({super.key, required this.title, required this.tracks});
  final String title;

  /// Lagu bergenre [title] (kategori lament-api).
  final List<Track> tracks;

  @override
  State<JelajahScreen> createState() => _JelajahScreenState();
}

class _JelajahScreenState extends State<JelajahScreen> {
  late final _tracks = [...widget.tracks]..shuffle();
  late final _c = FixedExtentScrollController(initialItem: _tracks.length ~/ 2);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    final ext = 50 * u;
    return Scaffold(
      body: Column(children: [
        statusGap(context),
        backRow(context, middle: ttl(context, widget.title, size: 16), right: GestureDetector(
                onTap: () => showListSheet(context, widget.title, _tracks), child: ic(context, LucideIcons.ellipsis))),
        Expanded(
          child: ListWheelScrollView.useDelegate(
            controller: _c,
            itemExtent: ext,
            diameterRatio: 1000, // datar; lengkungnya dari Transform di bawah
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: (_) => HapticFeedback.selectionClick(),
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: _tracks.length,
              builder: (_, i) => AnimatedBuilder(
                animation: _c,
                builder: (_, _) {
                  final k = _c.hasClients ? i - _c.offset / ext : 0.0;
                  final a = k.abs();
                  final on = a < .5;
                  final t = _tracks[i];
                  return Opacity(
                    opacity: (1 - a * .25).clamp(0, 1),
                    child: Transform(
                      alignment: Alignment.centerLeft,
                      transform: Matrix4.translationValues(a * a * 8 * u, 0, 0)..rotateZ(k * -5 * 3.14159 / 180),
                      child: Container(
                        height: 44 * u,
                        margin: EdgeInsets.symmetric(horizontal: 14 * u),
                        padding: EdgeInsets.only(right: on ? 8 * u : 0),
                        decoration: BoxDecoration(
                            color: on ? s.surfaceContainerHigh : null, borderRadius: BorderRadius.circular(999)),
                        child: Row(children: [
                          Vinyl(size: 40 * u, label: tintOf(t, Theme.of(context).brightness), track: t),
                          SizedBox(width: 10 * u),
                          Expanded(
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: AppTheme.body(11 * u, color: s.onSurface, weight: FontWeight.w600)),
                              Text(artistNames(t), maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: AppTheme.body(9.5 * u, color: s.secondary)),
                            ]),
                          ),
                          if (on)
                            pill(context, 'Putar',
                                bg: s.onSurface, fg: s.surface, onTap: () => nowPlaying.play(_tracks, i, source: widget.title)),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
