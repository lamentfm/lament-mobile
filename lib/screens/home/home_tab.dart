import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/track.dart';
import '../../widgets/settings_sheet.dart';
import 'widgets/trending_tracks.dart';

class HomeTab extends StatelessWidget {
  final List<Track> tracks;
  final Map<String, String> artistImages;
  final Future<void> Function() onRefresh;

  const HomeTab({
    Key? key,
    required this.tracks,
    required this.artistImages,
    required this.onRefresh,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).primaryColor;
    final size = MediaQuery.of(context).size;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Stack(
            children: [
              // Top Accent Box based on ronas11.webp
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: size.height * 0.4,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: const BorderRadius.only(
                      bottomRight: Radius.circular(60),
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 60), // SafeArea padding equivalent
                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            'Discover',
                            style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => showSettingsSheet(context),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.more_horiz, color: Colors.white, size: 24),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Artist Cards Section (Vertical Rounded Rectangles)
                  if (artistImages.isNotEmpty)
                    SizedBox(
                      height: 220, // Taller vertical rectangle
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        itemCount: artistImages.length,
                        itemBuilder: (context, index) {
                          final artistName = artistImages.keys.elementAt(index);
                          final artistImg = artistImages.values.elementAt(index);
                          return Container(
                            width: 140, // Vertical rectangle proportions
                            margin: const EdgeInsets.only(right: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              image: DecorationImage(
                                image: NetworkImage(artistImg),
                                fit: BoxFit.cover,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 10,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                // Subtle gradient overlay for text readability
                                Positioned(
                                  bottom: 0,
                                  left: 0,
                                  right: 0,
                                  height: 80,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: const BorderRadius.only(
                                        bottomLeft: Radius.circular(24),
                                        bottomRight: Radius.circular(24),
                                      ),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withValues(alpha: 0.8),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                // Text label at bottom-left
                                Positioned(
                                  bottom: 16,
                                  left: 16,
                                  right: 60, // Leave space for play button
                                  child: Text(
                                    artistName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.spaceGrotesk(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ),
                                // White circular play button at bottom-right
                                Positioned(
                                  bottom: 12,
                                  right: 12,
                                  child: Container(
                                    width: 44, // Match reference image size
                                    height: 44,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.play_arrow_rounded,
                                        color: Colors.black,
                                        size: 28,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 32),
                  // Tracks List directly on top of the accent box and overflowing below
                  if (tracks.isNotEmpty) ...[
                    TrendingTracks(tracks: tracks),
                  ],
                  const SizedBox(height: 120), // Bottom padding for floating navbar
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

