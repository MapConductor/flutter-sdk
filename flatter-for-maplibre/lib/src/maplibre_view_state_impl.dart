import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/foundation.dart';

import 'maplibre_design.dart';
import 'maplibre_map_view_holder.dart';
import 'maplibre_view_controller_interface.dart';

abstract interface class MapLibreViewStateInterface
    implements MapViewStateInterface<MapLibreMapDesignTypeInterface> {}

class MapLibreViewState extends MapViewState<MapLibreMapDesignTypeInterface>
    implements MapLibreViewStateInterface {
  MapLibreViewState({
    this.id = 'maplibre',
    MapLibreMapDesignTypeInterface? mapDesignType,
    MapCameraPosition? cameraPosition,
    MapCameraPosition? initialCameraPosition,
  }) : _design = mapDesignType ?? MapLibreDesign.DemoTiles,
       super(initialCameraPosition: cameraPosition ?? initialCameraPosition) {
    if (cameraPosition != null && initialCameraPosition != null) {
      throw ArgumentError(
        'Specify either cameraPosition or initialCameraPosition',
      );
    }
    serviceRegistry.register(
      VectorStyleSupportKey,
      VectorStyleAsDesign<MapLibreMapDesignTypeInterface>(
        this,
        urlOf: (design) => design.styleJsonURL,
        designFor: (url, rules) =>
            MapLibreDesign(id: url, styleJsonURL: url, attributionRules: rules),
      ),
    );
  }

  @override
  final String id;
  late final _designChanged = ValueNotifier<MapLibreMapDesignTypeInterface>(
    _design,
  );
  Listenable get designChanged => _designChanged;
  MapLibreMapDesignTypeInterface _design;

  @override
  MapLibreMapDesignTypeInterface get mapDesignType => _design;

  @override
  set mapDesignType(MapLibreMapDesignTypeInterface value) {
    onMapDesignTypeChange(value);
    final controller = attachedMapController;
    if (controller is MapLibreViewControllerInterface)
      controller.setMapDesignType(value);
  }

  void setController(
    MapLibreViewControllerInterface controller, {
    bool moveToInitialCamera = true,
  }) => attachController(controller, moveToInitialCamera: moveToInitialCamera);

  // Native callbacks update the state without sending the request back.
  void onMapDesignTypeChange(MapLibreMapDesignTypeInterface value) {
    if (identical(_design, value)) return;
    final notifier = _designChanged;
    _design = value;
    notifier.value = value;
  }

  void updateCameraPosition(MapCameraPosition cameraPosition) =>
      setCameraPositionInternal(cameraPosition);

  @override
  MapLibreMapViewHolderInterface? getMapViewHolder() {
    final holder = super.getMapViewHolder();
    return holder is MapLibreMapViewHolderInterface ? holder : null;
  }
}

typedef MapLibreViewStateImpl = MapLibreViewState;

class MapLibreMapViewSaver extends BaseMapViewSaver<MapLibreViewStateImpl> {
  const MapLibreMapViewSaver();

  @override
  void saveMapDesign(MapLibreViewState state, Bundle bundle) {
    final design = state.mapDesignType;
    bundle['id'] = design.id;
    bundle['styleJsonURL'] = design.styleJsonURL;
    MapViewStateBundle.putAttributionRules(bundle, design.attributionRules);
  }

  @override
  MapLibreViewState createState(
    String stateId,
    Bundle? mapDesignBundle,
    MapCameraPosition cameraPosition,
  ) {
    final design = mapDesignBundle ?? const <String, dynamic>{};
    final legacy = design.containsKey('position');
    return MapLibreViewState(
      id: stateId,
      cameraPosition: cameraPosition,
      mapDesignType: MapLibreDesign(
        id:
            design[legacy ? 'design' : 'id'] as String? ??
            MapLibreDesign.OsmBright.id,
        styleJsonURL:
            design[legacy ? 'style' : 'styleJsonURL'] as String? ??
            MapLibreDesign.OsmBright.styleJsonURL,
        attributionRules: MapViewStateBundle.getAttributionRules(
          design,
          key: legacy ? 'rules' : MapViewStateBundle.KEY_ATTRIBUTION_RULES,
        ),
      ),
    );
  }
}
