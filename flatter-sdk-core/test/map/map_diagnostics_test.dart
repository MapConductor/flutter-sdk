import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> logs;
  setUp(() {
    logs = [];
    final original = MapDiagnostics.sink;
    MapDiagnostics.sink = MapDiagnosticsSink(logs.add);
    MapDiagnostics.resetWarnings();
    addTearDown(() {
      MapDiagnostics.sink = original;
      MapDiagnostics.resetWarnings();
    });
  });

  test('diagnostics are emitted only for requested capabilities', () {
    expect(
        MapDiagnostics.reportIfRequested(
          requested: false,
          capability: MapCapability.MarkerDrag,
          level: MapDiagnosticLevel.Unsupported,
          provider: 'provider',
          reason: 'engine limitation',
        ),
        isFalse);
    expect(logs, isEmpty);
    expect(
        MapDiagnostics.reportIfRequested(
          requested: true,
          capability: MapCapability.MarkerDrag,
          level: MapDiagnosticLevel.Unsupported,
          provider: 'provider',
          reason: 'engine limitation',
        ),
        isTrue);
    expect(
        logs.single,
        contains(
            'markerDrag is not supported by provider (engine limitation)'));
  });

  test('provider, capability and level each participate in deduplication', () {
    bool report(String provider, MapCapability capability,
            MapDiagnosticLevel level) =>
        MapDiagnostics.report(
            provider: provider,
            capability: capability,
            level: level,
            reason: 'test');
    expect(report('one', MapCapability.Marker, MapDiagnosticLevel.Unsupported),
        isTrue);
    expect(report('one', MapCapability.Marker, MapDiagnosticLevel.Unsupported),
        isFalse);
    expect(report('two', MapCapability.Marker, MapDiagnosticLevel.Unsupported),
        isTrue);
    expect(report('one', MapCapability.Circle, MapDiagnosticLevel.Unsupported),
        isTrue);
    expect(report('one', MapCapability.Marker, MapDiagnosticLevel.Degraded),
        isTrue);
    expect(logs, hasLength(4));
  });

  test('gesture diagnostics warn only when disabling and use the setting name',
      () {
    for (final requested in [true, false, false]) {
      MapUISettingsDiagnostics.warnIfRequested(
        requested: requested,
        gesture: MapGesture.Tilt,
        provider: 'provider',
        reason: 'bundled',
      );
    }
    expect(logs.single,
        'tiltGesture cannot be changed on provider (bundled); the setting is ignored.');
  });
}
