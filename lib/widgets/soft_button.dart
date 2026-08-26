import 'package:flutter/material.dart';

class SoftButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;

  const SoftButton({
    super.key,
    required this.text,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            // Soft dark shadow (bottom right)
            BoxShadow(
              color: isDark ? Colors.black.withValues(alpha: 0.5) : Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(3, 3),
            ),
            // Soft light shadow (top left)
            BoxShadow(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
              blurRadius: 10,
              offset: const Offset(-3, -3),
            ),
          ],
        ),
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }
}
