import 'package:flutter_test/flutter_test.dart';
import 'package:lament_mobile/core/api_service.dart';

void main() {
  test('reff = baris berulang paling sering, kemunculan pertama', () {
    final l = <Lyric>[
      (t: 0, text: 'baris pembuka yang panjang'),
      (t: 10, text: 'ini baris reff yang diulang'),
      (t: 20, text: 'baris tengah yang panjang'),
      (t: 30, text: 'Ini baris reff yang diulang '),
      (t: 40, text: 'pendek'),
      (t: 50, text: 'pendek'),
    ];
    expect(hookOf(l)!.t, 10);
  });
  test('tanpa pengulangan: sepertiga lagu; tanpa waktu: null', () {
    final l = [for (var i = 0; i < 6; i++) (t: i * 10, text: 'baris berbeda nomor $i')];
    expect(hookOf(l)!.t, 20);
    expect(hookOf([(t: -1, text: 'lirik contoh tanpa waktu')]), isNull);
  });
}
