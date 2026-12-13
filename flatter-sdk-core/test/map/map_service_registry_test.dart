import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MutableMapServiceRegistry registry;
  final plain = MapServiceKey<String>();
  final marker = MapServiceKey<String>(capability: MapCapability.Marker);
  final circle = MapServiceKey<String>(capability: MapCapability.Circle);
  setUp(() => registry = MutableMapServiceRegistry());

  test('typed put, get, has and overwrite', () {
    expect(registry.get(plain), isNull);
    expect(registry.has(plain), isFalse);
    registry.put(plain, 'first');
    expect(registry.get(plain), 'first');
    registry.put(plain, 'second');
    expect(registry.get(plain), 'second');
    expect(registry.has(plain), isTrue);
    expect(registry.get(MapServiceKey<String>()), isNull);
  });

  test('remove only affects the specified service and its own declaration', () {
    registry.put(marker, 'marker');
    registry.put(circle, 'circle');
    registry.remove(plain);
    registry.remove(marker);
    expect(registry.get(marker), isNull);
    expect(registry.capabilityStatus(MapCapability.Marker),
        MapCapabilityStatus.Unknown);
    expect(registry.get(circle), 'circle');
    expect(registry.capabilityStatus(MapCapability.Circle),
        MapCapabilityStatus.Supported);
  });

  test('clear removes services and declarations', () {
    registry.put(marker, 'marker');
    registry.declareUnsupported(MapCapability.Circle, 'unsupported');
    registry.clear();
    expect(registry.get(marker), isNull);
    expect(registry.declaredCapabilities(), isEmpty);
  });

  test('unregistered and empty registries distinguish unknown from unsupported',
      () {
    expect(registry.capabilityStatus(MapCapability.Marker),
        MapCapabilityStatus.Unknown);
    expect(registry.capabilityStatus(MapCapability.Marker).isKnownUnsupported,
        isFalse);
    expect(EmptyMapServiceRegistry.get(marker), isNull);
    expect(EmptyMapServiceRegistry.capabilityStatus(MapCapability.Marker),
        MapCapabilityStatus.Unknown);
    final declaration =
        registry.declareUnsupported(MapCapability.Circle, 'unsupported');
    expect(
        registry.capabilityStatus(MapCapability.Circle).reason, 'unsupported');
    expect(registry.capabilityStatus(MapCapability.Circle).isKnownUnsupported,
        isTrue);
    declaration.dispose();
    expect(registry.capabilityStatus(MapCapability.Circle),
        MapCapabilityStatus.Unknown);
  });

  test('degraded and approximated capabilities remain usable', () {
    expect(MapCapabilityStatus.Supported.isFullySupported, isTrue);
    for (final status in const [
      MapCapabilityStatus.Degraded('degraded'),
      MapCapabilityStatus.Approximated('approximated'),
    ]) {
      expect(status.isFullySupported, isFalse);
      expect(status.isUsable, isTrue);
      expect(status.isKnownUnsupported, isFalse);
    }
  });

  test('disposal restores a previous explicit declaration', () {
    const original = MapCapabilityStatus.Degraded('degraded');
    registry.declare(MapCapability.Marker, original);
    final service = registry.register(marker, 'native');
    expect(registry.capabilityStatus(MapCapability.Marker),
        MapCapabilityStatus.Supported);
    service.dispose();
    expect(registry.get(marker), isNull);
    expect(registry.capabilityStatus(MapCapability.Marker), original);
  });

  test(
      'an overwritten ticket cannot remove the replacement service or capability',
      () {
    final old = registry.register(marker, 'old');
    final replacement = registry.register(marker, 'new');
    old.dispose();
    expect(registry.get(marker), 'new');
    expect(registry.capabilityStatus(MapCapability.Marker),
        MapCapabilityStatus.Supported);
    replacement.dispose();
    expect(registry.capabilityStatus(MapCapability.Marker),
        MapCapabilityStatus.Unknown);
  });

  test('plusAssign and += dispose registrations once', () {
    var registrations = MapServiceRegistrations();
    var count = 0;
    registrations.plusAssign(MapServiceRegistration(() => count++));
    registrations += MapServiceRegistration(() => count++);
    registrations.disposeAll();
    registrations.disposeAll();
    expect(count, 2);
  });

  test('group disposal is idempotent and removes only owned entries', () {
    final group = MapServiceRegistrations();
    group.add(registry.register(marker, 'native'));
    group.add(registry.declareUnsupported(MapCapability.Circle, 'unsupported'));
    registry.put(plain, 'still here');
    group.disposeAll();
    group.disposeAll();
    expect(registry.get(marker), isNull);
    expect(registry.declaredCapabilities(), isEmpty);
    expect(registry.get(plain), 'still here');
  });

  test('capability IDs are unique and round trip', () {
    expect(MapCapability.values.map((capability) => capability.id).toSet(),
        hasLength(MapCapability.values.length));
    for (final capability in MapCapability.values) {
      expect(MapCapability.fromId(capability.id), capability);
    }
    expect(MapCapability.fromId('unrecognised'), isNull);
  });
}
