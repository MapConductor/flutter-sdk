import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('projection check reports only known unsupported features once', () {
    final old = MapDiagnostics.sink;
    addTearDown(() {
      MapDiagnostics.sink = old;
      MapDiagnostics.resetWarnings();
    });
    final warnings = <String>[];
    MapDiagnostics.sink = MapDiagnosticsSink(warnings.add);
    final registry = MutableMapServiceRegistry();
    bool check() => ScreenProjectionRequirement.check(
        registry: registry, provider: 'Test', feature: 'InfoBubble');
    expect(check(), isTrue);
    registry.declareUnsupported(
        MapCapability.ScreenProjectionSync, 'async only');
    expect(check(), isFalse);
    expect(check(), isFalse);
    expect(warnings.single, contains('async only'));
  });

  for (final status in [
    MapCapabilityStatus.Supported,
    const MapCapabilityStatus.Degraded('degraded'),
    const MapCapabilityStatus.Approximated('approximate')
  ]) {
    test('accepts usable screen projection: $status', () {
      final registry = MutableMapServiceRegistry();
      registry.declare(MapCapability.ScreenProjectionSync, status);
      expect(
          ScreenProjectionRequirement.check(
              registry: registry, provider: 'Test', feature: 'InfoBubble'),
          isTrue);
    });
  }
}
