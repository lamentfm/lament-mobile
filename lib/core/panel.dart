import 'package:flutter/material.dart';

/// Now Playing sebagai kartu yang ditarik dari mini player (player.html): 0 = tertutup, 1 = penuh.
/// Nilainya mengikuti jari saat mini player atau Now Playing digeser.
class PlayerPanel {
  AnimationController? c;
  double height = 1; // tinggi layar, untuk mengubah geseran px jadi nilai 0..1

  static const _curve = Cubic(.2, .8, .2, 1);

  bool get isOpen => (c?.value ?? 0) > 0;
  void open() {
    _from = null;
    c?.animateTo(1, curve: _curve);
  }

  void close() {
    _from = null;
    c?.animateTo(0, curve: _curve);
  }

  /// [dy] positif = jari turun.
  void drag(double dy) {
    if (c == null) return;
    _from ??= c!.value;
    c!.value -= dy / height;
  }

  double? _from; // nilai saat geseran dimulai

  /// [vy] kecepatan jari (positif = turun) saat dilepas.
  void settle(double vy) {
    if (c == null) return;
    final from = _from ?? c!.value;
    _from = null;
    if (vy < -300) return open();
    if (vy > 300) return close();
    // Cukup ditarik seperempat jalan untuk pindah keadaan, lepas pelan pun tetap jadi.
    from < .5 ? (c!.value > .25 ? open() : close()) : (c!.value < .75 ? close() : open());
  }
}

final panel = PlayerPanel();

/// Navigator di dalam area tab, supaya mini player + navbar tetap ada di halaman album, artis, dll.
final innerNav = GlobalKey<NavigatorState>();

void pushInner(Widget page) {
  panel.close();
  innerNav.currentState?.push(MaterialPageRoute(builder: (_) => page));
}
