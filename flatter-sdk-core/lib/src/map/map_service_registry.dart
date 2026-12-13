import 'map_capability.dart';

class MapServiceKey<T extends Object> {
  MapServiceKey({this.capability});

  final MapCapability? capability;
}

abstract class MapServiceRegistry {
  const MapServiceRegistry();
  T? get<T extends Object>(MapServiceKey<T> key);
  bool has<T extends Object>(MapServiceKey<T> key) => get(key) != null;
  MapCapabilityStatus capabilityStatus(MapCapability capability) =>
      MapCapabilityStatus.Unknown;
}

class MapServiceRegistration {
  MapServiceRegistration(this._dispose);
  void Function()? _dispose;
  void dispose() {
    final dispose = _dispose;
    _dispose = null;
    dispose?.call();
  }
}

class MapServiceRegistrations {
  final _registrations = <MapServiceRegistration>[];
  MapServiceRegistration add(MapServiceRegistration registration) {
    _registrations.add(registration);
    return registration;
  }

  void plusAssign(MapServiceRegistration registration) {
    add(registration);
  }

  MapServiceRegistrations operator +(MapServiceRegistration registration) {
    plusAssign(registration);
    return this;
  }

  void disposeAll() {
    final snapshot = List.of(_registrations);
    _registrations.clear();
    for (final registration in snapshot) {
      registration.dispose();
    }
  }
}

class MutableMapServiceRegistry extends MapServiceRegistry {
  final _services =
      <MapServiceKey<Object>, (Object, Object, MapServiceRegistration?)>{};
  final _capabilities = <MapCapability, Map<Object, MapCapabilityStatus>>{};

  void clear() {
    _services.clear();
    _capabilities.clear();
  }

  void put<T extends Object>(MapServiceKey<T> key, T value) {
    register(key, value);
  }

  MapServiceRegistration register<T extends Object>(
      MapServiceKey<T> key, T value) {
    remove(key);
    final identity = Object();
    final capability = key.capability;
    final declaration = capability == null
        ? null
        : declare(capability, MapCapabilityStatus.Supported);
    _services[key] = (identity, value, declaration);
    return MapServiceRegistration(() {
      if (identical(_services[key]?.$1, identity)) remove(key);
    });
  }

  void remove<T extends Object>(MapServiceKey<T> key) {
    _services.remove(key)?.$3?.dispose();
  }

  MapServiceRegistration declare(
      MapCapability capability, MapCapabilityStatus status) {
    final token = Object();
    final generations = _capabilities.putIfAbsent(capability, () => {});
    generations[token] = status;
    return MapServiceRegistration(() {
      if (!identical(_capabilities[capability], generations)) return;
      generations.remove(token);
      if (generations.isEmpty) _capabilities.remove(capability);
    });
  }

  MapServiceRegistration declareUnsupported(
          MapCapability capability, String reason) =>
      declare(capability, MapCapabilityStatus.Unsupported(reason));

  Map<MapCapability, MapCapabilityStatus> declaredCapabilities() => {
        for (final entry in _capabilities.entries)
          entry.key: entry.value.values.last
      };

  @override
  MapCapabilityStatus capabilityStatus(MapCapability capability) =>
      _capabilities[capability]?.values.last ?? MapCapabilityStatus.Unknown;

  @override
  T? get<T extends Object>(MapServiceKey<T> key) => _services[key]?.$2 as T?;
}

const EmptyMapServiceRegistry = _EmptyMapServiceRegistry();

class _EmptyMapServiceRegistry extends MapServiceRegistry {
  const _EmptyMapServiceRegistry();
  @override
  T? get<T extends Object>(MapServiceKey<T> key) => null;
}
