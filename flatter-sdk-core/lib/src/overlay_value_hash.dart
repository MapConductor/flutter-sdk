import 'dart:typed_data';

int signedInt32(int value) {
  final unsigned = value % 4294967296;
  return unsigned >= 2147483648 ? unsigned - 4294967296 : unsigned;
}

int combineOverlayHashes(Iterable<int> values, {int seed = 0}) =>
    values.fold(seed, (hash, value) => signedInt32(31 * hash + value));

int overlayFloatHash(double value) {
  if (value.isNaN) return 2143289344;
  return (ByteData(4)..setFloat32(0, value)).getInt32(0);
}

int overlayValueHash(Object? value) {
  if (value == null) return 0;
  if (value is bool) return value ? 1231 : 1237;
  if (value is String) return combineOverlayHashes(value.codeUnits);
  return value.hashCode;
}

int overlayDoubleHash(double value) {
  if (value.isNaN) return 2146959360;
  final data = ByteData(8)..setFloat64(0, value);
  return signedInt32(data.getUint32(0) ^ data.getUint32(4));
}

int overlayListHash(List<Object?> values, {int seed = 0}) =>
    combineOverlayHashes(values.map(overlayValueHash), seed: seed);

bool overlayListEquals<T>(List<T> a, List<T> b, [bool Function(T, T)? equals]) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!(equals?.call(a[i], b[i]) ?? a[i] == b[i])) return false;
  }
  return true;
}
