import 'dart:typed_data';

extension FixedPoint on double {
  String toFixed([int decimals = 0]) => _toFixed(this, decimals);
}

String toFixed(double value, [int decimals = 0]) => _toFixed(value, decimals);

String _toFixed(double value, int decimals) {
  if (!value.isFinite) return value.toString();
  final bits = ByteData(8)..setFloat64(0, value.abs());
  final upper = bits.getUint32(0);
  final exponent = (upper >> 20) & 0x7ff;
  var significand =
      (BigInt.from(upper & 0xfffff) << 32) | BigInt.from(bits.getUint32(4));
  if (exponent != 0) significand |= BigInt.one << 52;
  final shift = (exponent == 0 ? 1 : exponent) - 1075;
  final numeral =
      decimals >= 0 ? significand * BigInt.from(10).pow(decimals) : significand;
  var scaled = shift >= 0 ? numeral << shift : numeral >> -shift;
  if (decimals < 0) scaled ~/= BigInt.from(10).pow(-decimals);
  final sign = value < 0 && scaled != BigInt.zero ? '-' : '';
  if (decimals <= 0) {
    return scaled == BigInt.zero ? '0' : '$sign$scaled${'0' * -decimals}';
  }
  final digits = scaled.toString().padLeft(decimals + 1, '0');
  final separator = digits.length - decimals;
  return '$sign${digits.substring(0, separator)}.${digits.substring(separator)}';
}
