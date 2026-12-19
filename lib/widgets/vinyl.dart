import 'package:flutter/material.dart';

import '../models/track.dart';
import 'cover.dart';

/// Piringan .vinyl (style.css): alur #121214/#1c1c20 tiap 3px, label inset 32% dengan cincin 2px #0a0a0c, lubang inset 47%.
class Vinyl extends StatelessWidget {
  const Vinyl({super.key, required this.size, this.label = const Color(0xFFC07168), this.track});
  final double size;
  final Color label;

  /// Cover lagu sebagai label tengah (kelas k di mockup = pengganti cover). Tanpa ini label warna polos.
  final Track? track;

  @override
  Widget build(BuildContext context) {
    final disc = CustomPaint(
      size: Size.square(size),
      painter: _VinylPainter(label, MediaQuery.sizeOf(context).width / 222),
    );
    if (track == null) return disc;
    return Stack(
      alignment: Alignment.center,
      children: [
        disc,
        Cover(track: track!, size: size * .36, round: true, thumb: size * .36 <= 40), // kecil (Jelajahi): small; player: biasa
        Container(
          width: size * .06,
          height: size * .06,
          decoration: const BoxDecoration(color: Color(0xFF0A0A0C), shape: BoxShape.circle),
        ),
      ],
    );
  }
}

class _VinylPainter extends CustomPainter {
  _VinylPainter(this.label, this.u);
  final Color label;
  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF121214));
    // repeating-radial-gradient: 2px gelap, 1px terang
    final groove = Paint()
      ..color = const Color(0xFF1C1C20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = u;
    for (var g = 2.5 * u; g < r; g += 3 * u) {
      canvas.drawCircle(c, g, groove);
    }
    final lr = r * .36; // inset 32% -> diameter 36%
    canvas.drawCircle(c, lr + 2 * u, Paint()..color = const Color(0xFF0A0A0C));
    canvas.drawCircle(c, lr, Paint()..color = label);
    canvas.drawCircle(c, r * .06, Paint()..color = const Color(0xFF0A0A0C)); // inset 47%
  }

  @override
  bool shouldRepaint(_VinylPainter old) => old.label != label || old.u != u;
}

/// .spin: satu putaran tiap [period] (bawaan 9 detik) saat [on]; diam bila animasi dikurangi.
class Spin extends StatefulWidget {
  const Spin({super.key, required this.on, required this.child, this.period = const Duration(seconds: 9)});
  final bool on;
  final Widget child;
  final Duration period;

  @override
  State<Spin> createState() => _SpinState();
}

class _SpinState extends State<Spin> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Spin old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() => widget.on && !MediaQuery.disableAnimationsOf(context) ? _c.repeat() : _c.stop();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _c, child: widget.child);
}
