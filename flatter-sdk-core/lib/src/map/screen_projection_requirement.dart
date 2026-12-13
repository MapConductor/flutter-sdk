import 'map_capability.dart';
import 'map_diagnostics.dart';
import 'map_service_registry.dart';

abstract final class ScreenProjectionRequirement {
  static bool check(
      {required MapServiceRegistry registry,
      required String provider,
      required String feature}) {
    const capability = MapCapability.ScreenProjectionSync;
    final status = registry.capabilityStatus(capability);
    if (!status.isKnownUnsupported) return true;
    MapDiagnostics.report(
        capability: capability,
        level: MapDiagnosticLevel.Unsupported,
        provider: provider,
        reason: status.reason ??
            'this provider has no synchronous coordinate conversion',
        subject: feature);
    return false;
  }
}
