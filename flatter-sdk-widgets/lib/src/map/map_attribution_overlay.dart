import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

/// The attributions a map shows (`resolveMapAttributions`): a band at the
/// bottom right, as wide as its text, joined by " | ".
/// android-sdk-compose's `MapAttributionOverlay`; ios-sdk and the JS UI layers
/// draw the same band.
///
/// Attributions may hold HTML (`<a href=...>© OSM</a>`); android renders it,
/// this shows the text.
class MapAttributionOverlay extends StatelessWidget {
  const MapAttributionOverlay({super.key, required this.attributions});

  final List<String> attributions;

  @override
  Widget build(BuildContext context) {
    if (attributions.isEmpty) return const SizedBox.shrink();
    final text = attributions.map(attributionText).join(' | ');
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomRight,
        // The bottom edge sits on the map's: a floating band reads as
        // outside the map, and then not as this map's attribution.
        child: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: FractionallySizedBox(
            widthFactor: 0.98,
            alignment: Alignment.bottomRight,
            child: Align(
              alignment: Alignment.bottomRight,
              widthFactor: 1,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: const BoxDecoration(color: Color(0xd9ffffff)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  child: Text(
                    text,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xff222222),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final _tag = RegExp(r'<[^>]*>');
const _entities = {
  '&copy;': '©',
  '&lt;': '<',
  '&gt;': '>',
  '&quot;': '"',
  '&#39;': "'",
  '&nbsp;': ' ',
  // Last, so that an escaped entity ("&amp;lt;") stays one.
  '&amp;': '&',
};

/// [attribution] without its HTML tags and with the usual entities decoded.
String attributionText(String attribution) {
  var text = attribution.replaceAll(_tag, '');
  _entities.forEach((entity, char) => text = text.replaceAll(entity, char));
  return text.trim();
}

/// The attributions of one map, kept for a [MapAttributionOverlay]: the map
/// view calls [update] when the camera, the design or the content's raster
/// layers change (android's `MapViewBase` resolves them on recomposition).
class MapAttributions extends ValueNotifier<List<String>> {
  MapAttributions() : super(const []);

  /// Resolves the design's rules and the visible raster layers' for
  /// [camera] (`resolveMapAttributions`).
  void update({
    required Object? design,
    required Iterable<RasterLayerState> rasterLayers,
    required MapCameraPositionInterface camera,
  }) {
    final rules =
        design is MapDesignTypeInterface ? design.attributionRules : const <AttributionRule>[];
    final next = resolveMapAttributions(rules, rasterLayers, camera);
    if (!listEquals(next, value)) value = next;
  }
}
