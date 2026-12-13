import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toFixed truncates toward zero and defaults to zero digits', () {
    expect(3.99.toFixed(), '3');
    expect(toFixed(-3.99), '-3');
    expect((-3.99).toFixed(1), '-3.9');
    expect(123.0.toFixed(-1), '120');
    expect(double.nan.toFixed(), 'NaN');
    expect(double.negativeInfinity.toFixed(), '-Infinity');
  });
}
