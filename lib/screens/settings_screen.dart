import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/updater.dart';
import '../providers/theme_provider.dart';
import '../widgets/ui.dart';

/// kondisi.html "Pengaturan": grup Tampilan, Pemutaran, Penyimpanan; nilai di kanan.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    final p = context.watch<ThemeProvider>();

    Widget h(String t) => Padding(
          padding: EdgeInsets.only(top: 12 * u, bottom: 4 * u),
          child: Text(t, style: AppTheme.body(9 * u, color: s.secondary)),
        );

    Widget r(String label, Widget value, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 8 * u),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: s.onSurface.withValues(alpha: .07)))),
            child: Row(children: [Expanded(child: Text(label, style: AppTheme.body(11 * u, color: s.onSurface))), value]),
          ),
        );

    Widget val(String t) => Text(t, style: AppTheme.body(9.5 * u, color: s.secondary));

    // .sw: 26x15, kenop 11.
    Widget sw(bool on) => AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 26 * u,
          height: 15 * u,
          padding: EdgeInsets.all(2 * u),
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
              color: on ? s.primary : s.onSurface.withValues(alpha: .25), borderRadius: BorderRadius.circular(999)),
          child: Container(width: 11 * u, height: 11 * u, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
        );

    const modes = [('Terang', ThemeMode.light), ('Gelap', ThemeMode.dark), ('Sistem', ThemeMode.system)];
    final cacheMb = (PaintingBinding.instance.imageCache.currentSizeBytes / 1048576).toStringAsFixed(0);

    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        statusGap(context),
        backRow(context, middle: ttl(context, 'Pengaturan', size: 16)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14 * u),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            h('Tampilan'),
            // .seg: 3 kolom, latar s2, padding 3, jarak 3; pilihan aktif berlatar s + bayangan.
            Container(
              padding: EdgeInsets.all(3 * u),
              decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(8 * u)),
              child: Row(children: [
                for (final (label, mode) in modes) ...[
                  if (mode != ThemeMode.light) SizedBox(width: 3 * u),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => p.setThemeMode(mode),
                      child: Container(
                        padding: EdgeInsets.symmetric(vertical: 5 * u),
                        alignment: Alignment.center,
                        decoration: p.themeMode == mode
                            ? BoxDecoration(
                                color: s.surfaceContainer,
                                borderRadius: BorderRadius.circular(6 * u),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), offset: Offset(0, 1 * u), blurRadius: 3 * u)],
                              )
                            : null,
                        child: Text(label, style: AppTheme.body(9.5 * u, color: s.onSurface)),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
            r('Gaya player', val(p.vinyl ? 'Piringan' : 'Cover persegi'), p.toggleVinyl),
            r('Ukuran lirik', val(const ['Kecil', 'Sedang', 'Besar'][p.lyricSize]), p.cycleLyricSize),
            h('Pemutaran'),
            r('Putar otomatis lagu serupa', sw(p.autoplay), p.toggleAutoplay),
            r('Hemat data', sw(p.saveData), p.toggleSaveData),
            h('Penyimpanan'),
            r('Hapus cache', val('$cacheMb MB'), () {
              PaintingBinding.instance.imageCache.clear();
              setState(() {});
              snack(context, 'Cache dihapus');
            }),
            ListenableBuilder(
              listenable: updater,
              builder: (_, _) => r('Versi', val(updater.current), () async {
                final found = await updater.check();
                if (!context.mounted) return;
                snack(context, switch (found) {
                  true => 'Versi ${updater.version} tersedia',
                  false => 'Sudah versi terbaru',
                  null => 'Gagal mengecek versi terbaru',
                });
              }),
            ),
          ]),
        ),
      ]),
    );
  }
}
