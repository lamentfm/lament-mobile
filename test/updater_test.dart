import 'package:flutter_test/flutter_test.dart';
import 'package:lament_mobile/core/updater.dart';

void main() {
  test('versi dibandingkan sebagai angka', () {
    expect(isNewer('1.1.9', '1.1.8'), isTrue);
    expect(isNewer('1.1.10', '1.1.9'), isTrue);
    expect(isNewer('1.1.8', '1.1.8'), isFalse);
    expect(isNewer('1.1.9', '1.2.0'), isFalse);
  });
  test('hash diambil dari baris file yang tepat', () {
    final a = 'a' * 64, b = 'b' * 64;
    final sums = '$a *lament-v1.1.8-arm64-v8a.apk\r\n$b  lament-v1.1.8-universal.apk\n';
    expect(shaFor(sums, 'lament-v1.1.8-arm64-v8a.apk'), a);
    expect(shaFor(sums, 'lament-v1.1.8-universal.apk'), b);
    expect(shaFor(sums, 'lament-v1.1.8-x86.apk'), isNull);
    expect(shaFor('Not Found', 'lament-v1.1.8-arm64-v8a.apk'), isNull);
  });
}
