import 'dart:convert';
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flutter_test/flutter_test.dart';

class _Controller implements MapLibreViewControllerInterface {
  final designs = <String>[];
  final moves = <MapCameraPosition>[];
  @override
  void setMapDesignType(MapLibreMapDesignTypeInterface value) =>
      designs.add(value.id);
  @override
  void moveCamera(MapCameraPosition position) => moves.add(position);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const saver = MapLibreMapViewSaver();
  test(
    'state writes dispatch once, native updates do not echo and stale detach is ignored',
    () {
      final camera = MapCameraPosition(
        position: const GeoPoint.fromLatLong(35, 139),
        zoom: 14,
      );
      final state = MapLibreViewState(cameraPosition: camera);
      final old = _Controller(), current = _Controller();
      state.setController(old, moveToInitialCamera: false);
      expect(old.moves, isEmpty);
      state.setController(current);
      expect(current.moves.single, same(camera));
      state.detachController(old);
      final changes = <String>[];
      state.designChanged.addListener(
        () => changes.add(state.mapDesignType.id),
      );
      state.mapDesignType = MapLibreDesign.OsmBright;
      state.onMapDesignTypeChange(MapLibreDesign.OsmBrightEn);
      state.detachController(current);
      state.mapDesignType = MapLibreDesign.OsmBrightJa;
      expect(old.designs, isEmpty);
      expect(current.designs, [MapLibreDesign.OsmBright.id]);
      expect(changes, [
        MapLibreDesign.OsmBright.id,
        MapLibreDesign.OsmBrightEn.id,
        MapLibreDesign.OsmBrightJa.id,
      ]);
    },
  );
  test(
    'save uses Android bundle keys and separates state id from design id',
    () {
      final state = MapLibreViewState(
        id: 'map',
        mapDesignType: MapLibreDesign(id: 'design', styleJsonURL: 'style'),
      );
      final data = jsonDecode(saver.save(state)) as Map;
      expect(
        data.keys,
        unorderedEquals(['stateId', 'mapDesign', 'camera', 'uiSettings']),
      );
      expect(data['stateId'], 'map');
      expect(data['mapDesign'], {
        'id': 'design',
        'styleJsonURL': 'style',
        'attributionRules': {'count': 0},
      });
      expect(data['camera'].containsKey('position'), isFalse);
      expect(data['uiSettings']['scrollGesture'], isTrue);
    },
  );
  test(
    'missing map design and UI settings use Android restoration defaults',
    () {
      final state = saver.restore(
        '{"stateId":"m","camera":{"latitude":35,"longitude":139,"zoom":12}}',
      );
      expect(state.mapDesignType.id, MapLibreDesign.OsmBright.id);
      expect(
        state.mapDesignType.styleJsonURL,
        MapLibreDesign.OsmBright.styleJsonURL,
      );
      expect(state.cameraPosition.zoom, 12);
      expect(state.uiSettings, same(MapUISettings.Default));
      expect(() => saver.restore('{}'), throwsFormatException);
    },
  );
  test(
    'old flat Flutter data migrates with partial padding, gesture flags and bounds',
    () {
      final state = saver.restore(
        jsonEncode({
          'id': 'saved',
          'design': 'custom',
          'style': 'url',
          'rules': [
            {
              'text': '©',
              'min': 0,
              'max': 12,
              'bounds': [
                [-10, 170, 0],
                [10, -170, 0],
              ],
            },
          ],
          'position': [21, -157, 30],
          'zoom': null,
          'tilt': 0,
          'bearing': null,
          'fov': 35,
          'padding': [20, null, null, null],
          'scroll': false,
          'rotate': true,
          'zoomGesture': true,
          'tiltGesture': false,
          'uiPadding': [1, 2, 3, 4],
        }),
      );
      expect(state.cameraPosition.isZoomSpecified, isFalse);
      expect(state.cameraPosition.fov, 35);
      expect(
        (state.cameraPosition.paddings as MapPaddings).isLeftSpecified,
        isTrue,
      );
      expect(
        (state.cameraPosition.paddings as MapPaddings).isTopSpecified,
        isFalse,
      );
      final restored = saver.restore(saver.save(state));
      expect(restored.cameraPosition.position.altitude, 30);
      expect(restored.uiSettings.scrollGesture, isFalse);
      expect(restored.uiSettings.paddings.top, 2);
      expect(restored.mapDesignType.id, 'custom');
      expect(
        restored
            .mapDesignType
            .attributionRules
            .single
            .bounds!
            .northEast!
            .longitude,
        -170,
      );
    },
  );
}
