import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Same role as android-sdk's `object MapLibreRasterHeaderInjector`: one
/// shared hook, with each registrant's rules keyed by its owner.
abstract final class MapLibreRasterHeaderInjector {
  static const _channel = MethodChannel(
    'com.mapconductor/maplibre/rasterHeaders',
  );

  /// The native side keys rules by an int; owners are any Dart object.
  static final _ownerIds = Expando<int>('MapLibreRasterHeaderInjector');
  static int _nextOwner = 0;

  static int _ownerId(Object owner) =>
      _ownerIds[owner] ??= ++_nextOwner;

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Replaces one registrant's rules.
  static Future<void> apply(List<RasterLayerState> states, Object owner) async {
    if (!_supported) return;
    final rules = RasterHeaderRuleSet.makeRules(states);
    await _replace(owner, rules);
  }

  /// Removes one registrant's rules.
  static Future<void> remove(Object owner) async {
    if (!_supported) return;
    await _replace(owner, const []);
  }

  static Future<void> _replace(Object owner, List<RasterHeaderRule> rules) async {
    await _channel.invokeMethod<void>('replace', {
      'owner': _ownerId(owner),
      'rules': [
        for (final rule in rules)
          {
            'host': rule.host,
            'port': rule.port,
            'headers': {
              if (rule.userAgent != null) 'User-Agent': rule.userAgent,
              ...rule.extraHeaders,
            },
          },
      ],
    });
  }

}
