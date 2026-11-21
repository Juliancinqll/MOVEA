import 'package:flutter_test/flutter_test.dart';
import 'package:movea/utils/format.dart';

void main() {
  test('formatPrice', () {
    expect(formatPrice(1900), 'S/ 19.00');
    expect(formatPrice(0), 'S/ 0.00');
  });

  test('formatDuration', () {
    expect(formatDuration(45), '45s');
    expect(formatDuration(125), '2:05');
  });

  test('formatTotalDuration', () {
    expect(formatTotalDuration(600), '10min');
    expect(formatTotalDuration(3900), '1h 5min');
  });
}
