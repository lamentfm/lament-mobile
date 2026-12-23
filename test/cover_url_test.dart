import 'package:flutter_test/flutter_test.dart';
import 'package:lament_mobile/models/track.dart';
import 'package:lament_mobile/widgets/cover.dart';

Track t(String? thumb) => Track(
    id: 'x', title: 'x', audioUrl: '', duration: 0, artists: const [],
    coverUrl: 'https://cdn/i_large.webp?v=1', coverThumb: thumb);

void main() {
  test('varian cover mengikuti ukuran tampil', () {
    final c = t('https://cdn/i_small.webp?v=1');
    expect(Cover.url(c, 64), 'https://cdn/i_small.webp?v=1'); // gambar kecil sampai 64 px
    expect(Cover.url(c, 146), 'https://cdn/i_medium.webp?v=1'); // baris lagu: small 64 px kelihatan buram
    expect(Cover.url(c, 253), 'https://cdn/i_medium.webp?v=1'); // hasil teratas
    expect(Cover.url(c, 900), 'https://cdn/i_large.webp?v=1'); // player
    expect(Cover.url(t(null), 146), 'https://cdn/i_large.webp?v=1'); // tanpa thumb
  });
}
