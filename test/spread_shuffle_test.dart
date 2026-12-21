import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lament_mobile/core/now_playing.dart';
import 'package:lament_mobile/models/track.dart';

void main() {
  test('acak menyebar artis: tidak ada artis yang sama berturut-turut, semua lagu tetap ada', () {
    // Seperti Library: 12 Ariana, 10 The Weeknd, 8 Taylor Swift, 6 lagu dari 6 artis lain.
    var n = 0;
    Track t(String a) => Track(
        id: '${n++}', title: '', audioUrl: 'x', coverUrl: '', duration: 1, artists: [Artist(id: a, name: a)]);
    final l = [
      for (var i = 0; i < 12; i++) t('Ariana'),
      for (var i = 0; i < 10; i++) t('Weeknd'),
      for (var i = 0; i < 8; i++) t('Taylor'),
      for (var i = 0; i < 6; i++) t('lain$i'),
    ];
    for (var seed = 0; seed < 200; seed++) {
      final s = spreadShuffle(l, Random(seed));
      expect(s.map((x) => x.id).toSet(), l.map((x) => x.id).toSet());
      for (var i = 1; i < s.length; i++) {
        expect(s[i].artists.first.name == s[i - 1].artists.first.name, isFalse, reason: 'seed $seed posisi $i');
      }
    }
  });
}
