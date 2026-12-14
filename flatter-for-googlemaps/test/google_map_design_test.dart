import 'package:flatter_for_googlemaps/flatter_for_googlemaps.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

void main() {
  connectKeepsDesignTests();
  test('designs keep the Android map type ids', () {
    expect(GoogleMapDesign.None.id, 0);
    expect(GoogleMapDesign.Normal.id, 1);
    expect(GoogleMapDesign.Satellite.id, 2);
    expect(GoogleMapDesign.Terrain.id, 3);
    expect(GoogleMapDesign.Hybrid.id, 4);
    for (final design in [
      GoogleMapDesign.None,
      GoogleMapDesign.Normal,
      GoogleMapDesign.Satellite,
      GoogleMapDesign.Terrain,
      GoogleMapDesign.Hybrid,
    ]) {
      expect(identical(GoogleMapDesign.Create(design.id), design), isTrue);
      expect(googleMapType(design).index, design.id);
    }
    expect(GoogleMapDesign.Create(42), same(GoogleMapDesign.None));
    expect(googleMapType(GoogleMapDesign.Custom(42)), gm.MapType.none);
  });

  test('the saver brings back predefined and custom designs', () {
    const saver = GoogleMapViewSaver();
    final camera = MapCameraPosition(
      position: const GeoPoint.fromLatLong(21.3, -157.8),
      zoom: 9,
    );
    final state = GoogleMapViewState(
      id: 'saved',
      mapDesignType: GoogleMapDesign.Satellite,
      cameraPosition: camera,
    );
    final restored = saver.restore(saver.save(state));
    expect(restored.id, 'saved');
    expect(restored.mapDesignType, same(GoogleMapDesign.Satellite));
    expect(restored.cameraPosition.zoom, 9);

    final rules = [AttributionRule(attribution: 'Imagery © test')];
    state.mapDesignType = GoogleMapDesign.Custom(2, attributionRules: rules);
    final custom = saver.restore(saver.save(state));
    expect(custom.mapDesignType, isNot(same(GoogleMapDesign.Satellite)));
    expect(custom.mapDesignType.id, 2);
    expect(
      custom.mapDesignType.attributionRules.single.attribution,
      'Imagery © test',
    );
  });

  test('a design read back from the map keeps the app\'s rules', () {
    final rules = [AttributionRule(attribution: 'mine')];
    final state = GoogleMapViewState(
      mapDesignType: GoogleMapDesign.Custom(1, attributionRules: rules),
    );
    state.onMapDesignTypeChange(GoogleMapDesign.Normal);
    expect(state.mapDesignType.attributionRules.single.attribution, 'mine');
    state.onMapDesignTypeChange(GoogleMapDesign.Hybrid);
    expect(state.mapDesignType, same(GoogleMapDesign.Hybrid));
  });
}

/// Remembers designs like GoogleMapViewController: starts at None and reports
/// its design as soon as a listener is set.
class _DesignController implements GoogleMapViewControllerInterface {
  GoogleMapDesignType design = GoogleMapDesign.None;
  final sent = <GoogleMapDesignType>[];
  GoogleMapDesignTypeChangeHandler? listener;

  @override
  void setMapDesignType(GoogleMapDesignType value) {
    sent.add(value);
    design = value;
    listener?.call(value);
  }

  @override
  void setMapDesignTypeChangeListener(
    GoogleMapDesignTypeChangeHandler listener,
  ) {
    this.listener = listener;
    listener(design);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void connectKeepsDesignTests() {
  test('connecting a controller keeps the state\'s design', () {
    final state = GoogleMapViewState(mapDesignType: GoogleMapDesign.Terrain);
    final controller = _DesignController();
    state.connectController(controller, moveToInitialCamera: false);
    expect(state.mapDesignType.getValue(), MAP_TYPE_TERRAIN);
    expect(controller.sent.map((d) => d.getValue()), [MAP_TYPE_TERRAIN]);
    expect(controller.design.getValue(), MAP_TYPE_TERRAIN);
  });
}
