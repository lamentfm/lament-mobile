import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lament_mobile/widgets/cover.dart';

/// [px] piksel RGBA dari daftar (warna, jumlah).
ByteData img(List<(int, int, int, int)> px) {
  final b = BytesBuilder();
  for (final (r, g, bl, n) in px) {
    for (var i = 0; i < n; i++) {
      b.add([r, g, bl, 255]);
    }
  }
  return ByteData.sublistView(b.toBytes());
}

void main() {
  test('cover biru berlatar putih tetap biru', () {
    final c = pickTint(img([(250, 250, 250, 400), (40, 90, 200, 60), (90, 140, 230, 60), (20, 50, 140, 56)]))!;
    expect(HSLColor.fromColor(c).hue, inInclusiveRange(200, 235));
  });
  test('cover hitam putih: null (pakai terakota)', () {
    expect(pickTint(img([(250, 250, 250, 300), (10, 10, 10, 200), (128, 128, 128, 76)])), isNull);
  });
}
