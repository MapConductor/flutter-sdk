import 'dart:developer' as developer;

import 'map_capability.dart';

enum MapDiagnosticLevel {
  Unsupported('is not supported by', 'the request is ignored.'),
  Degraded('is only partially supported by',
      'the result differs from other providers.'),
  Approximated(
      'is approximated by', 'values may differ slightly from other providers.'),
  Ignored('cannot be changed on', 'the setting is ignored.');

  const MapDiagnosticLevel(this.phrase, this.consequence);
  final String phrase;
  final String consequence;
}

/// Where [MapDiagnostics] reports go (Kotlin `MapDiagnostics.Sink`).
class MapDiagnosticsSink {
  const MapDiagnosticsSink(this._log);

  final void Function(String message) _log;

  void log(String message) => _log(message);
}

void _logWarning(String message) =>
    developer.log(message, name: 'MapConductor', level: 900);

abstract final class MapDiagnostics {
  /// The default logs a warning. Tests and custom loggers replace it.
  static MapDiagnosticsSink sink = const MapDiagnosticsSink(_logWarning);
  static final _reported = <(String, MapCapability, MapDiagnosticLevel)>{};

  static bool report({
    required MapCapability capability,
    required MapDiagnosticLevel level,
    required String provider,
    required String reason,
    String? subject,
  }) {
    if (!_reported.add((provider, capability, level))) return false;
    sink.log(
        '${subject ?? capability.id} ${level.phrase} $provider ($reason); ${level.consequence}');
    return true;
  }

  static bool reportIfRequested({
    required bool requested,
    required MapCapability capability,
    required MapDiagnosticLevel level,
    required String provider,
    required String reason,
    String? subject,
  }) =>
      requested &&
      report(
          capability: capability,
          level: level,
          provider: provider,
          reason: reason,
          subject: subject);

  static void resetWarnings() => _reported.clear();
}
