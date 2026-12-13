part of '../../../main.dart';

class StoreMapPageViewModel {
  static final initCameraPosition = MapCameraPosition(
    position: const GeoPoint.fromLatLong(21.382314, -157.933097),
    zoom: 10,
    bearing: 0,
    tilt: 0,
  );
  final selectedMarker = ValueNotifier<MarkerState?>(null);
  MapLibreViewState? mapViewState;
  List<MarkerState> markerList = [];
  void onMapViewChanged(MapLibreViewState value) {
    selectedMarker.value = null;
    mapViewState = value;
  }

  void onMarkerClick(MarkerState marker) => selectedMarker.value = marker;
  void onMapClick(GeoPoint point) => selectedMarker.value = null;
  String onDirectionButtonClick(MarkerState marker) {
    final info = marker.extra;
    final query = info is StoreInfo
        ? Uri.encodeComponent(info.address)
        : '${marker.position.latitude},${marker.position.longitude}';
    return 'google.navigation:q=$query';
  }

  void dispose() => selectedMarker.dispose();
}
