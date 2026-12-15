import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme.dart';
import '../widgets/vinyl.dart';

/// Pembuka "tirai terangkat" (referensi/gaya.html, bagian Pembuka).
/// [child] (beranda) sudah dibangun di bawah tirai, jadi data dimuat selama animasi.
/// Buka pertama: 2,6 dtk penuh. Buka berikutnya: intro dilewati, sekitar 1,5 dtk.
class LamentSplash extends StatefulWidget {
  const LamentSplash({super.key, required this.child});
  final Widget child;

  @override
  State<LamentSplash> createState() => _LamentSplashState();
}

class _LamentSplashState extends State<LamentSplash> with SingleTickerProviderStateMixin {
  static const _ms = 2600.0;
  static const _arang = Color(0xFF12100E);
  static const _kertas = Color(0xFFEFE8DE);

  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  bool _done = false;
  // Beranda pindah posisi di pohon saat tirai selesai; GlobalKey memindahkannya utuh, bukan membuat
  // MainWrapper baru (yang membuat daftar lagu diminta dua kali).
  final _home = GlobalKey();

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _done = true);
    });
    _start();
  }

  Future<void> _start() async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('splash_seen') ?? false;
    await prefs.setBool('splash_seen', true);
    // Tunggu font (sekali unduh, lalu ter-cache) supaya "lament" tidak berganti huruf.
    // Pembukaan berikutnya font sudah tersimpan di HP, jadi cukup tunggu sebentar.
    await GoogleFonts.pendingFonts([AppTheme.logo(27), AppTheme.ttl(19), AppTheme.sub(12), AppTheme.body(11), AppTheme.body(11, weight: FontWeight.w600)])
        .timeout(Duration(milliseconds: seen ? 150 : 800), onTimeout: () => []);
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _done = true);
      return;
    }
    if (!seen) {
      _c.forward(from: 0).ignore();
      return;
    }
    // Sudah pernah lihat animasi penuh: langsung tirai terangkat (1500 ms dari 2600) dalam 650 ms.
    _c.value = 1500 / _ms;
    _c.animateTo(1, duration: const Duration(milliseconds: 650)).ignore();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _home, child: widget.child);
    if (_done) return child;
    final size = MediaQuery.sizeOf(context);
    final obj = size.shortestSide * .54; // .slv2 width 54%

    return AnimatedBuilder(
      animation: _c,
      child: child,
      builder: (context, home) {
        final t = _c.value * _ms;
        double seg(double a, double b, [Curve c = Curves.linear]) =>
            c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
        const easeOut = Cubic(.2, .8, .2, 1);
        const easeInOut = Cubic(.7, 0, .2, 1);

        // Sampul naik masuk, lalu menghentak kecil saat piringan kembali.
        final inn = seg(0, 360, easeOut);
        final bump = t < 1365 ? seg(1260, 1365) : 1 - seg(1365, 1500);
        // Piringan keluar ke kanan sambil berputar, berhenti, lalu masuk lagi.
        final out = seg(330, 780, easeOut);
        final back = seg(1050, 1290, const Cubic(.7, 0, .3, 1));
        final deg = t < 780 ? 200 * out : (t < 1050 ? 200 + 90 * seg(780, 1050) : 290 + 110 * back);
        // Tirai terangkat, beranda naik dari bawah.
        final lift = seg(1600, 2350, easeInOut);
        final rise = seg(1800, 2600, easeOut);

        return Stack(children: [
          Transform.translate(
            offset: Offset(0, 26 * (1 - rise)),
            child: Opacity(opacity: .3 + .7 * rise, child: home),
          ),
          Transform.translate(
            offset: Offset(0, -size.height * lift),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.elliptical(size.width * .5 * lift, size.height * .16 * lift),
              ),
              child: Material(
                color: AppTheme.terracotta,
                child: SizedBox.expand(
                  child: Transform.translate(
                    offset: Offset(0, size.height * .4 * lift), // sampul tertinggal di belakang tirai
                    child: Center(
                      child: SizedBox.square(
                        dimension: obj,
                        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                          Transform.translate(
                            offset: Offset(obj / .54 * .5 * .58 * (out - back), 22 * (1 - inn)),
                            child: Transform.rotate(
                              angle: deg * math.pi / 180,
                              child: Opacity(opacity: inn, child: Vinyl(size: obj / .54 * .5, label: _kertas)),
                            ),
                          ),
                          Opacity(
                            opacity: inn,
                            child: Transform.translate(
                              offset: Offset(0, 22 * (1 - inn)),
                              child: Transform.scale(
                                scale: (.92 + .08 * inn) * (1 + .035 * bump),
                                child: _sleeve(obj),
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }

  Widget _sleeve(double s) => Container(
        width: s,
        height: s,
        padding: EdgeInsets.all(s / 120 * 10), // .slv2 120px, padding 10
        decoration: BoxDecoration(
          color: _arang,
          borderRadius: BorderRadius.circular(3),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .6), offset: const Offset(16, 0), blurRadius: 30, spreadRadius: -14),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: s / 120 * 9,
              height: s / 120 * 9,
              decoration: const BoxDecoration(color: AppTheme.terracotta, shape: BoxShape.circle),
            ),
            Text('lament', style: AppTheme.logo(s / 120 * 27, color: _kertas)),
          ],
        ),
      );
}
