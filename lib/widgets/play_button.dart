import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Reusable play button matching cleanMinimalist2 reference.
/// Pill-shaped, subtle neumorphic look.
class PlayButton extends StatelessWidget {
  final VoidCallback onTap;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const PlayButton({
    super.key,
    required this.onTap,
    this.fontSize = 13,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F3F7),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.4)
                  : Colors.black.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(2, 2),
            ),
            BoxShadow(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : Colors.white,
              blurRadius: 6,
              offset: const Offset(-2, -2),
            ),
          ],
        ),
        child: Text(
          'Play',
          style: GoogleFonts.spaceGrotesk(
            fontWeight: FontWeight.w700,
            fontSize: fontSize,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }
}
