import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../models/track.dart';
import '../../widgets/settings_sheet.dart';
import '../../widgets/soft_button.dart';
import '../player_screen.dart';

class ExploreTab extends StatefulWidget {
  final List<Track> tracks;
  final bool isLoading;

  const ExploreTab({
    Key? key,
    required this.tracks,
    required this.isLoading,
  }) : super(key: key);

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  late PageController _pageController;
  late int _selectedExploreIndex;

  @override
  void initState() {
    super.initState();
    _selectedExploreIndex = widget.tracks.length > 3 ? 3 : 0;
    _pageController = PageController(
      viewportFraction: 0.13,
      initialPage: _selectedExploreIndex,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // Update selected index if tracks list changes and is smaller
  @override
  void didUpdateWidget(ExploreTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tracks != oldWidget.tracks) {
      if (_selectedExploreIndex >= widget.tracks.length && widget.tracks.isNotEmpty) {
        _selectedExploreIndex = widget.tracks.length - 1;
        _pageController.jumpToPage(_selectedExploreIndex);
      }
    }
  }

  // Full circular image matching user request
  Widget _buildVinylCover(String url, double radius) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(4, 4),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(-2, -2),
          ),
        ],
        image: url.isEmpty ? null : DecorationImage(
          image: NetworkImage(url),
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Compact header matching reference
          Padding(
            padding: const EdgeInsets.only(
                top: 8, left: 24, right: 24, bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Explore',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black,
                    letterSpacing: -0.5,
                  ),
                ),
                GestureDetector(
                  onTap: () => showSettingsSheet(context),
                  child: Icon(
                    LucideIcons.ellipsis,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.7)
                        : Colors.black.withValues(alpha: 0.5),
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          // Content
          Expanded(
            child: widget.isLoading
              ? const Center(child: CircularProgressIndicator())
              : widget.tracks.isEmpty
                  ? const Center(child: Text('No tracks available'))
                  : AnimatedBuilder(
                      animation: _pageController,
                      builder: (context, child) {
                        return PageView.builder(
                          controller: _pageController,
                          scrollDirection: Axis.vertical,
                          onPageChanged: (index) {
                            setState(() {
                              _selectedExploreIndex = index;
                            });
                          },
                          itemCount: widget.tracks.length,
                          itemBuilder: (context, index) {
                            double page = index.toDouble();
                            if (_pageController.position.haveDimensions) {
                              page = _pageController.page ?? index.toDouble();
                            }
                            
                            double diff = (index - page);
                            
                            // 2D Rotation: Sumbu di KANAN (sesuai instruksi)
                            // Top (diff < 0) rotates CW (+ angle)
                            // Bottom (diff > 0) rotates CCW (- angle)
                            double angle = -diff * 0.08;
                            
                            // Arc translation: push top and bottom items to the RIGHT (gentle curve)
                            double offsetX = (diff * diff) * 12.0;
                            
                            // Fade out items further from center (slower fade so 7 items are visible)
                            double opacity = (1 - (diff.abs() * 0.25)).clamp(0.0, 1.0);
                            
                            // No scaling so items stay visually tight
                            double scale = 1.0;

                            final track = widget.tracks[index];
                            final isSelected = index == _selectedExploreIndex;

                            Widget content;
                            if (isSelected) {
                              content = Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(left: 32), // Shift right to let vinyl overlap
                                    child: Container(
                                      height: 68, // STRICT HEIGHT to prevent ballooning
                                      padding: const EdgeInsets.only(left: 56, right: 8),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                                        borderRadius: BorderRadius.circular(34),
                                        boxShadow: [
                                          BoxShadow(
                                            color: isDark ? Colors.black.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.04),
                                            blurRadius: 15,
                                            offset: const Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min, // SHRINK WRAP width!
                                        children: [
                                          Flexible( // Allows truncation without forcing max width
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  track.title,
                                                  style: GoogleFonts.spaceGrotesk(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 16,
                                                    letterSpacing: -0.5,
                                                    color: Theme.of(context).colorScheme.onSurface,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                if (track.artists.isNotEmpty)
                                                  Text(
                                                    track.artists.first.name,
                                                    style: GoogleFonts.spaceGrotesk(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w500,
                                                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          SoftButton(
                                            text: 'Play',
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                            onTap: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => PlayerScreen(track: track),
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  // Overlapping Vinyl
                                  Hero(
                                    tag: 'cover_${track.id}_explore',
                                    child: _buildVinylCover(track.smallImage, 42), // Radius 42 -> Diameter 84. Sticks out 8px top/bottom from the 68px tall card!
                                  ),
                                ],
                              );
                            } else {
                              content = Row(
                                children: [
                                  Hero(
                                    tag: 'cover_${track.id}_explore',
                                    child: _buildVinylCover(track.smallImage, 38),
                                  ),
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
                                            fontSize: 15,
                                            letterSpacing: -0.5,
                                            color: Theme.of(context).colorScheme.onSurface,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        if (track.artists.isNotEmpty)
                                          Text(
                                            track.artists.first.name,
                                            style: GoogleFonts.spaceGrotesk(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }

                            return OverflowBox(
                              maxHeight: 150,
                              child: Transform.translate(
                                offset: Offset(offsetX, 0),
                                child: Transform.rotate(
                                  angle: angle,
                                  alignment: Alignment.centerRight,
                                  child: Transform.scale(
                                    scale: scale,
                                    child: Opacity(
                                      opacity: opacity,
                                      child: GestureDetector(
                                        onTap: () {
                                          if (!isSelected) {
                                            _pageController.animateToPage(
                                              index, 
                                              duration: const Duration(milliseconds: 300), 
                                              curve: Curves.easeOut,
                                            );
                                          } else {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => PlayerScreen(track: track),
                                              ),
                                            );
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 24),
                                          child: content,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}
