import 'package:flutter/material.dart';
import '../../../models/track.dart';
import '../../../widgets/track_card.dart';
import '../../player_screen.dart';

class TrendingTracks extends StatefulWidget {
  final List<Track> tracks;

  const TrendingTracks({
    Key? key,
    required this.tracks,
  }) : super(key: key);

  @override
  State<TrendingTracks> createState() => _TrendingTracksState();
}

class _TrendingTracksState extends State<TrendingTracks> {
  int _activeIndex = 3;

  @override
  Widget build(BuildContext context) {
    if (widget.tracks.isEmpty) return const SizedBox.shrink();

    // Skip the 6 we used in the carousel and take 10
    final highlightTracks = widget.tracks.skip(6).take(10).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: List.generate(highlightTracks.length, (index) {
          final track = highlightTracks[index];
          final isActive = index == _activeIndex;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TrackCard(
              track: track,
              isActive: isActive,
              onTap: () {
                setState(() => _activeIndex = index);
              },
              onPlayTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlayerScreen(track: track),
                  ),
                );
              },
            ),
          );
        }),
      ),
    );
  }
}
