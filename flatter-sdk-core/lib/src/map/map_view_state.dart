import '../overlay_collector.dart';
import '../controller/map_view_controller_interface.dart';
import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import 'map_camera_position_base.dart';
import 'map_service_registry.dart';
import 'map_ui_settings.dart';
import 'map_view_holder_interface.dart';

enum InitState {
  NotStarted,
  Initializing,
  SdkInitialized,
  MapViewCreated,
  MapCreating,
  MapCreated,
  MapLoaded,
  Failed,
}

abstract interface class MapViewStateInterface<ActualMapDesignType> {
  String get id;
  MapCameraPosition get cameraPosition;
  ActualMapDesignType get mapDesignType;
  set mapDesignType(ActualMapDesignType value);
  MutableMapServiceRegistry get serviceRegistry;
  MapUISettings get uiSettings;
  set uiSettings(MapUISettings value);

  void moveCameraTo(CameraTarget position, {int? durationMillis = 0});
  void fitBounds(GeoRectBounds bounds, {int padding = 0});
  MapViewHolderInterface<Object?, Object?>? getMapViewHolder();
}

abstract class MapViewState<ActualMapDesignType>
    implements MapViewStateInterface<ActualMapDesignType> {
  MapViewState({
    MapCameraPosition? initialCameraPosition,
    bool optimisticCameraUpdate = false,
  })  : _cameraPosition = initialCameraPosition ?? MapCameraPosition.Default,
        _optimisticCameraUpdate = optimisticCameraUpdate;

  @override
  final serviceRegistry = MutableMapServiceRegistry();
  @override
  MapUISettings uiSettings = MapUISettings.Default;

  final bool _optimisticCameraUpdate;
  MapViewControllerInterface? _attachedMapController;
  MapViewControllerInterface? get attachedMapController =>
      _attachedMapController;
  MapCameraPosition _cameraPosition;

  @override
  MapCameraPosition get cameraPosition => _cameraPosition;

  void attachController(MapViewControllerInterface controller,
      {bool moveToInitialCamera = true}) {
    _attachedMapController = controller;
    if (moveToInitialCamera) controller.moveCamera(_cameraPosition);
  }

  void detachController(MapViewControllerInterface controller) {
    if (identical(controller, _attachedMapController)) {
      _attachedMapController = null;
    }
  }

  void setCameraPositionInternal(MapCameraPosition cameraPosition) =>
      _cameraPosition = cameraPosition;

  /// Accepts a full or partial camera position, or a geographic target.
  @override
  void moveCameraTo(CameraTarget position, {int? durationMillis = 0}) {
    final camera = switch (position) {
      MapCameraPosition() => position,
      GeoPoint() => _cameraPosition.copy(position: position),
      _ => throw ArgumentError.value(
          position, 'position', 'Expected a camera or GeoPoint'),
    };
    final resolved = camera.resolvedOnto(_cameraPosition);
    final controller = _attachedMapController;
    if (controller == null || _optimisticCameraUpdate)
      _cameraPosition = resolved;
    if (controller == null) return;
    if (durationMillis == null || durationMillis == 0) {
      controller.moveCamera(resolved);
    } else {
      controller.animateCamera(resolved, durationMillis);
    }
  }

  @override
  void fitBounds(GeoRectBounds bounds, {int padding = 0}) =>
      _attachedMapController?.fitBounds(bounds, padding);

  @override
  MapViewHolderInterface<Object?, Object?>? getMapViewHolder() =>
      _attachedMapController?.holder;
}

abstract interface class MapOverlayInterface<T extends ComponentState> {
  OverlayStateFlow<T> get flow;
  Future<void> render(
      Map<String, T> data, MapViewControllerInterface controller);
}

class MapOverlayRegistry {
  final _overlays = <MapOverlayInterface<ComponentState>>[];

  void register(MapOverlayInterface<ComponentState> overlay) {
    if (!_overlays.contains(overlay)) _overlays.add(overlay);
  }

  List<MapOverlayInterface<ComponentState>> getAll() => List.of(_overlays);
}
