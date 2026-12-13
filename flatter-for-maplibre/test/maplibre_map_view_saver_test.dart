import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const saver = MapLibreMapViewSaver();

  test(
    'typed saver writes to the supplied Bundle and preserves other keys',
    () {
      final state = MapLibreViewState(
        id: 'bundle-id',
        mapDesignType: MapLibreDesign.OsmBright,
      );
      final void Function(MapLibreViewState, Bundle) saveDesign =
          saver.saveMapDesign;
      final Bundle design = {'existing': 42};
      saveDesign(state, design);
      expect(design['existing'], 42);
      expect(design['id'], state.mapDesignType.id);
      final Saver<MapLibreViewState, Bundle> typed = saver.createSaver();
      final Bundle data = typed.save(state);
      expect(data['stateId'], 'bundle-id');
      final restored = typed.restore(data);
      expect(restored.id, state.id);
      expect(
        restored.mapDesignType.styleJsonURL,
        state.mapDesignType.styleJsonURL,
      );
      expect(saver.save(restored), saver.save(state));
    },
  );

  test(
    'custom design, attribution, camera and UI settings survive restoration',
    () {
      final state =
          MapLibreViewState(
              id: 'maplibre-1',
              mapDesignType: MapLibreDesign(
                id: 'custom',
                styleJsonURL: MapLibreDesign.MapTilerTonerJa.styleJsonURL,
                attributionRules: [
                  const AttributionRule(attribution: '© test'),
                  AttributionRule(
                    attribution: '© ranged',
                    minZoom: 3,
                    maxZoom: 15,
                    bounds: GeoRectBounds(
                      southWest: const GeoPoint(latitude: -10, longitude: 170),
                      northEast: const GeoPoint.fromLatLong(10, -170),
                    ),
                  ),
                ],
              ),
              initialCameraPosition: MapCameraPosition(
                position: const GeoPoint(
                  latitude: 21.38,
                  longitude: -157.93,
                  altitude: 30,
                ),
                zoom: 12,
                bearing: 20,
                tilt: 10,
                paddings: const MapPaddings(left: 20),
              ),
            )
            ..uiSettings = const MapUISettings(
              rotateGesture: false,
              tiltGesture: false,
            );
      final restored = saver.restore(saver.save(state));
      expect(restored.id, state.id);
      expect(restored.mapDesignType.id, 'custom');
      expect(restored.mapDesignType.attributionRules.last.maxZoom, 15);
      expect(
        restored
            .mapDesignType
            .attributionRules
            .last
            .bounds
            ?.northEast
            ?.longitude,
        -170,
      );
      expect(restored.cameraPosition.equals(state.cameraPosition), isTrue);
      expect(restored.cameraPosition.position.altitude, 30);
      expect(restored.uiSettings.rotateGesture, isFalse);
      expect(restored.uiSettings.scrollGesture, isTrue);
      expect(saver.save(restored), saver.save(state));
    },
  );

  test('preset design survives restoration', () {
    final state = MapLibreViewState(
      id: 'maplibre-2',
      mapDesignType: MapLibreDesign.OsmBrightJa,
    );
    expect(
      saver.restore(saver.save(state)).mapDesignType.getValue(),
      MapLibreDesign.OsmBrightJa.getValue(),
    );
  });
}
