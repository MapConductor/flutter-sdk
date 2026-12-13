import 'dart:developer' as developer;

import '../internal_map_conductor_api.dart';
import 'raster_layer.dart';
import 'raster_layer_source.dart';

class RasterHeaderRule {
  const RasterHeaderRule(
      {required this.host,
      required this.port,
      required this.userAgent,
      required this.extraHeaders});

  final String host;
  final int? port;
  final String? userAgent;
  final Map<String, String> extraHeaders;
}

class RasterHeaderRuleSet {
  static final shared = RasterHeaderRuleSet();
  final _entries =
      <({WeakReference<Object> owner, List<RasterHeaderRule> rules})>[];

  bool get isEmpty {
    _purge();
    return _entries.isEmpty;
  }

  void setRules(List<RasterHeaderRule> rules, Object owner) {
    removeRules(owner);
    if (rules.isNotEmpty)
      _entries.add((owner: WeakReference(owner), rules: List.of(rules)));
  }

  void removeRules(Object owner) {
    _purge();
    _entries.removeWhere((entry) => identical(entry.owner.target, owner));
  }

  RasterHeaderRule? headersFor(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return null;
    _purge();
    for (final entry in _entries) {
      for (final rule in entry.rules) {
        if (rule.host == uri.host.toLowerCase() &&
            (rule.port == null || (uri.hasPort && rule.port == uri.port)) &&
            (rule.userAgent != null || rule.extraHeaders.isNotEmpty)) {
          return rule;
        }
      }
    }
    return null;
  }

  void _purge() => _entries.removeWhere((entry) => entry.owner.target == null);

  static List<RasterHeaderRule> makeRules(List<RasterLayerState> states) {
    final result = <RasterHeaderRule>[];
    for (final state in states) {
      final url = switch (state.source) {
        UrlTemplate(:final template) => template,
        TileJson(:final url) => url,
        ArcGisService(:final serviceUrl) => serviceUrl,
      };
      final uri = Uri.tryParse(url.split('{').first);
      if (uri == null || uri.host.isEmpty) continue;
      final userAgent = state.userAgent.trim();
      final headers = state.extraHeaders ?? const <String, String>{};
      if (userAgent.isEmpty && headers.isEmpty) continue;
      result.add(RasterHeaderRule(
          host: uri.host.toLowerCase(),
          port: uri.hasPort ? uri.port : null,
          userAgent: userAgent.isEmpty ? null : userAgent,
          extraHeaders: Map.unmodifiable(headers)));
    }
    return result;
  }

  /// The shared way for a provider that cannot send headers to say so rather
  /// than ignore them silently. [supportsUserAgent] is true for a provider
  /// that can send `userAgent` only.
  static void warnUnsupported(String provider, RasterLayerState state,
      [bool supportsUserAgent = false]) {
    final ignored = <String>[];
    if (!supportsUserAgent) {
      final ua = state.userAgent.trim();
      if (ua.isNotEmpty && ua != RasterLayerState.DEFAULT_USER_AGENT) {
        ignored.add('userAgent');
      }
    }
    if (state.extraHeaders?.isNotEmpty ?? false) ignored.add('extraHeaders');
    if (ignored.isEmpty) return;

    // Not again for the same layer: the update path runs often.
    final key = '$provider|${state.id}|${ignored.join(',')}';
    if (!_warnedKeys.add(key)) return;

    developer.log(
        '$provider RasterLayer: ${ignored.join(' / ')} is not supported '
        'and will be ignored. id=${state.id}',
        name: 'MapConductor',
        level: 900);
  }

  /// [warnUnsupported] for a web provider that sends `extraHeaders`: the
  /// browser never lets a page override `User-Agent`, whatever the provider,
  /// so only that is reported. Same wording as react-sdk's web warning.
  @InternalMapConductorApi()
  static void warnUserAgentUnsupportedOnWeb(
      String provider, RasterLayerState state) {
    final ua = state.userAgent.trim();
    if (ua.isEmpty || ua == RasterLayerState.DEFAULT_USER_AGENT) return;
    final key = '$provider|${state.id}|userAgent|web';
    if (!_warnedKeys.add(key)) return;
    developer.log(
        '$provider RasterLayer: userAgent is ignored on the web (browsers do '
        'not allow overriding User-Agent; the value is still passed through on '
        'Android and iOS). id=${state.id}',
        name: 'MapConductor',
        level: 900);
  }

  static final _warnedKeys = <String>{};
}
