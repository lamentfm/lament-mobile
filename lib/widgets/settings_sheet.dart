import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';

void showSettingsSheet(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = Theme.of(context).primaryColor;

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Container(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 48),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF111111) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildThemeOption(
              context: context,
              title: 'System Mode',
              icon: LucideIcons.smartphone,
              mode: ThemeMode.system,
              primary: primary,
            ),
            const SizedBox(height: 12),
            _buildThemeOption(
              context: context,
              title: 'Light Mode',
              icon: LucideIcons.sun,
              mode: ThemeMode.light,
              primary: primary,
            ),
            const SizedBox(height: 12),
            _buildThemeOption(
              context: context,
              title: 'Dark Mode',
              icon: LucideIcons.moon,
              mode: ThemeMode.dark,
              primary: primary,
            ),
          ],
        ),
      );
    },
  );
}

Widget _buildThemeOption({
  required BuildContext context,
  required String title,
  required IconData icon,
  required ThemeMode mode,
  required Color primary,
}) {
  final provider = Provider.of<ThemeProvider>(context, listen: false);
  final isSelected = provider.themeMode == mode;
  final isDark = Theme.of(context).brightness == Brightness.dark;

  return GestureDetector(
    onTap: () {
      provider.setThemeMode(mode);
      Navigator.pop(context);
    },
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: isSelected 
            ? primary.withValues(alpha: 0.15) 
            : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.1)),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSelected ? primary.withValues(alpha: 0.5) : Colors.transparent,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: isSelected ? primary : Theme.of(context).colorScheme.onSurface),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? primary : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          if (isSelected)
            Icon(LucideIcons.checkCircle2, color: primary),
        ],
      ),
    ),
  );
}
