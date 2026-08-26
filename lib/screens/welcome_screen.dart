import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/api_service.dart';
import '../models/track.dart';
import 'main/main_wrapper.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({Key? key}) : super(key: key);

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  List<String> _welcomeImages = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchWelcomeImages();
  }

  Future<void> _fetchWelcomeImages() async {
    try {
      final images = await ApiService().getWelcomeImages();
      if (!mounted) return;
      setState(() {
        _welcomeImages = images;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Overlapping vinyl discs using API images
  Widget _buildWelcomeVinyl(String url, double radius) {
    final primary = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.grey.shade300,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2), // Softer shadow
            blurRadius: 30,
            offset: const Offset(0, 15),
          )
        ],
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        // Glassy overlay to blend the image seamlessly with the pastel background
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.3), // Light reflection
            Colors.transparent,
            primary.withValues(alpha: 0.4), // Soft shadow matching the theme
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
      child: ClipOval(
        child: url.isNotEmpty
            ? Transform.scale(
                scale: 1.2, // Zoom in to crop out the horizontal frames/lines from the original API photos
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    primary.withValues(alpha: isDark ? 0.25 : 0.15), // Subtle ambient tint
                    BlendMode.srcATop, // Applies the tint like a premium photo filter
                  ),
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: Colors.grey.shade300),
                  ),
                ),
              )
            : Container(color: Colors.grey.shade300),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final primary = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Calculate a fog color that matches the blended background at the bottom of the stack
    final bgColor = Theme.of(context).scaffoldBackgroundColor;
    final fogColor = Color.alphaBlend(primary.withValues(alpha: isDark ? 0.2 : 0.15), bgColor);

    return Scaffold(
      body: Stack(
        children: [
          // Background Mesh/Glow blobs (Using RadialGradient for perfect softness, no hard edges)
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
          
          SafeArea(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: size.height - MediaQuery.of(context).padding.top - MediaQuery.of(context).padding.bottom,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),
                      
                      // Scattered cluster with Gradient Overlay blending (No ShaderMask glitch!)
                      SizedBox(
                        height: size.width * 1.0, // Increased to fit larger images
                        width: size.width,
                        child: _isLoading || _welcomeImages.isEmpty
                            ? const Center(child: CircularProgressIndicator())
                            : Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  if (_welcomeImages.length > 2)
                                    Positioned(
                                      top: 0,
                                      left: size.width * -0.10 , // Shifted right
                                      child: _buildWelcomeVinyl(_welcomeImages[2], size.width * 0.28), // Larger
                                    ),
                                  if (_welcomeImages.length > 1)
                                    Positioned(
                                      top: size.width * 0.15,
                                      left: size.width * 0.15, // Shifted right
                                      child: _buildWelcomeVinyl(_welcomeImages[1], size.width * 0.30), // Larger
                                    ),
                                  if (_welcomeImages.isNotEmpty)
                                    Positioned(
                                      top: size.width * 0.30,
                                      left: size.width * 0.40, // Shifted right
                                      child: _buildWelcomeVinyl(_welcomeImages[0], size.width * 0.34), // Largest
                                    ),
                                ],
                              ),
                      ),
                      const Spacer(flex: 2),
                      // Title section
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SHATTERED',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 48, 
                                height: 1.1,
                                letterSpacing: -1.0,
                                color: Theme.of(context).primaryColor,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'GLASS',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 48, 
                                height: 1.1,
                                letterSpacing: -1.0,
                                color: Theme.of(context).primaryColor.withValues(alpha: 0.5),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'LAMENT',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 48, 
                                height: 1.1,
                                letterSpacing: -1.0,
                                color: Theme.of(context).primaryColor,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(flex: 1),
                      Padding(
                        padding: const EdgeInsets.only(left: 24.0, right: 24.0, bottom: 40.0),
                        child:
                            // Real Glassmorphism Button with reduced width
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: 250, 
                                height: 44,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(26),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.1),
                                      blurRadius: 20,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(26),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30), // Heavy blur for actual glass effect
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(26),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.6),
                                          width: 1.5,
                                        ),
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Colors.white.withValues(alpha: 0.4),
                                            Colors.white.withValues(alpha: 0.1),
                                          ],
                                        ),
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(26),
                                          onTap: () {
                                            Navigator.pushReplacement(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) => const MainWrapper(),),
                                            );
                                          },
                                          child: Center(
                                            child: Text(
                                              'Get Started',
                                              style: GoogleFonts.spaceGrotesk(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700, // Bold again to stand out on glass
                                                color: isDark ? Colors.white : Colors.black87,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
