import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/track.dart';
import 'play_button.dart';

/// Track card matching cleanMinimalist2 reference.
///
/// Active: Card uses `right: 0` so ALL active tracks have the EXACT SAME 
/// right alignment without hardcoded widths (prevents overflow).
/// Left side uses ShaderMask to seamlessly fade the card (and its shadow)
/// into the background behind the album art.
///
/// Inactive: No card. Floating art + italic title.
class TrackCard extends StatelessWidget {
  final Track track;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onPlayTap;

  static const double itemHeight = 68.0;
  static const double artSize = 64.0;
  static const double cardLeftOffset = 16.0;

  const TrackCard({
    super.key,
    required this.track,
    required this.isActive,
    required this.onTap,
    required this.onPlayTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: double.infinity,
        height: itemHeight,
        child: isActive
            ? _buildActive(context)
            : _buildInactive(context),
      ),
    );
  }

  Widget _buildActive(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;

    final contentLeft = artSize + 12.0;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 1. The Card Body (Stretches perfectly to the right edge with right: 0)
        Positioned(
          left: cardLeftOffset,
          top: 0,
          bottom: 0,
          right: 0, // No more hardcoded width! Always consistent.
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(34),
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent, // Fades completely out on the left
                  cardColor.withValues(alpha: 0.8),
                  cardColor,          // Solid card body
                ],
                stops: const [0.0, 0.35, 0.5], // Transition happens behind the album art
              ),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.3)
                      : Colors.black.withValues(alpha: 0.08),
                  blurRadius: 16,
                  // Offset ke kanan supaya shadow di kiri (bagian transparan) kaga keliatan sama sekali
                  offset: const Offset(16, 4), 
                ),
              ],
            ),
          ),
        ),

        // 2. The Content (Text and Play Button) - Stretches perfectly to right edge
        Positioned(
          left: contentLeft,
          top: 0,
          bottom: 0,
          right: 0,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      style: GoogleFonts.spaceGrotesk(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        letterSpacing: -0.4,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    if (track.artists.isNotEmpty)
                      Text(
                        track.artists.first.name,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.4)
                              : Colors.black.withValues(alpha: 0.4),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PlayButton(onTap: onPlayTap),
              const SizedBox(width: 14), // Consistent padding on the right edge
            ],
          ),
        ),

        // 3. The Album Art (Always on top)
        Positioned(
          top: (itemHeight - artSize) / 2,
          left: 0,
          child: GestureDetector(
            onTap: onPlayTap,
            child: _CircularArt(url: track.smallImage, size: artSize),
          ),
        ),
      ],
    );
  }

  Widget _buildInactive(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        _CircularArt(url: track.smallImage, size: artSize),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                style: GoogleFonts.spaceGrotesk(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              if (track.artists.isNotEmpty)
                Text(
                  track.artists.first.name,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.5)
                        : Colors.black.withValues(alpha: 0.5),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          _formatDuration(track.duration),
          style: GoogleFonts.spaceGrotesk(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: isDark
                ? Colors.white.withValues(alpha: 0.4)
                : Colors.black.withValues(alpha: 0.4),
          ),
        ),
        const SizedBox(width: 8),
        Icon(
          Icons.more_horiz,
          size: 20,
          color: isDark
              ? Colors.white.withValues(alpha: 0.3)
              : Colors.black.withValues(alpha: 0.3),
        ),
        const SizedBox(width: 16),
      ],
    );
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }
}

class _CircularArt extends StatelessWidget {
  final String url;
  final double size;

  const _CircularArt({required this.url, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(2, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: url.isEmpty
            ? Container(
                width: size,
                height: size,
                color: Colors.grey.shade300,
              )
            : Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey.shade300,
                  ),
                ),
              ),
      ),
    );
  }
}
