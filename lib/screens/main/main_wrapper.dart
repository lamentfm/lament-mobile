import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/api_service.dart';
import '../../models/track.dart';
import '../home/home_tab.dart';
import '../explore/explore_tab.dart';

class MainWrapper extends StatefulWidget {
  const MainWrapper({Key? key}) : super(key: key);

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  int _currentIndex = 0; // Default to Home
  List<Track> _tracks = [];
  bool _isLoading = true;
  Map<String, String> _artistImages = {}; // Cache for artist images

  @override
  void initState() {
    super.initState();
    _fetchTracks();
  }

  Future<void> _fetchTracks() async {
    try {
      final tracks = await ApiService().getTracks();
      if (!mounted) return;
      
      setState(() {
        _tracks = tracks;
        _isLoading = false;
      });

      // Pre-fetch first few artist images for the highlight carousel
      for (var i = 0; i < (tracks.length > 6 ? 6 : tracks.length); i++) {
        if (tracks[i].artists.isNotEmpty) {
          final artistName = tracks[i].artists.first.name;
          if (!_artistImages.containsKey(artistName)) {
            ApiService().getArtistImageUrl(artistName).then((url) {
              if (mounted && url != null) {
                setState(() {
                  _artistImages[artistName] = url;
                });
              }
            });
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Widget _buildNavItem(IconData icon, int index) {
    final isActive = _currentIndex == index;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return IconButton(
      padding: EdgeInsets.zero,
      icon: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(10),
        child: Icon(
          icon,
          color: isActive
              ? (isDark ? Colors.white : Colors.black)
              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
          size: 24,
        ),
      ),
      onPressed: () => setState(() => _currentIndex = index),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final primary = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBody: true, // Allow content to scroll under the floating navbar
      body: Stack(
        children: [
          // Background Mesh/Glow blobs matching welcome_screen
          Positioned(
            top: -size.width * 0.5,
            right: -size.width * 0.5,
            child: Container(
              width: size.width * 1.5,
              height: size.width * 1.5,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    primary.withValues(alpha: isDark ? 0.2 : 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -size.height * 0.2,
            left: -size.width * 0.5,
            right: -size.width * 0.5,
            child: Container(
              height: size.height * 0.8,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    primary.withValues(alpha: isDark ? 0.3 : 0.25),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Main Content Layer
          IndexedStack(
            index: _currentIndex,
            children: [
              HomeTab(
                tracks: _tracks,
                artistImages: _artistImages,
                onRefresh: _fetchTracks,
              ),
              ExploreTab(
                tracks: _tracks,
                isLoading: _isLoading,
              ),
              const Center(child: Text('Search coming soon')),
              const Center(child: Text('Albums coming soon')),
              const Center(child: Text('Artists coming soon')),
            ],
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF111111) : Colors.white,
          border: Border(
            top: BorderSide(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05),
              width: 1.0,
            ),
          ),
        ),
        child: SafeArea(
          child: Container(
            height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildNavItem(LucideIcons.home, 0),
                _buildNavItem(LucideIcons.listMusic, 1),
                _buildNavItem(LucideIcons.search, 2),
                _buildNavItem(LucideIcons.disc, 3), // Albums
                _buildNavItem(LucideIcons.users, 4), // Artists
              ],
            ),
          ),
        ),
      ),
    );
  }
}
