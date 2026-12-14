part of '../../../main.dart';

/// A post office of `assets/post.geojson` (android-sdk example-app's
/// `com.mapconductor.postoffice.PostOffice`).
class PostOffice {
  const PostOffice({
    required this.name,
    required this.address,
    required this.position,
  });
  final String name;
  final String address;
  final GeoPoint position;
}

/// android-sdk example-app の `PostOfficeDataLoader.loadAllPostOffices`。
Future<List<PostOffice>> loadAllPostOffices() async {
  final data =
      jsonDecode(await rootBundle.loadString('assets/post.geojson')) as Map;
  return [
    for (final row in data['features'] as List)
      PostOffice(
        name: row['properties']['name'] as String? ?? '',
        address: row['properties']['address'] as String? ?? '',
        position: GeoPoint.fromLatLong(
          (row['geometry']['coordinates'][1] as num).toDouble(),
          (row['geometry']['coordinates'][0] as num).toDouble(),
        ),
      ),
  ];
}

/// android-sdk example-app の `MarkerClusterMapPageViewModel`。
class MarkerClusterMapPageViewModel {
  MarkerClusterMapPageViewModel({required this.postOfficeIcon});

  final MarkerIconInterface postOfficeIcon;

  static final initCameraPosition = MapCameraPosition(
    position: const GeoPoint.fromLatLong(35.68049, 139.76669),
    zoom: 10,
    bearing: 0,
    tilt: 0,
  );

  final markerList = ValueNotifier<List<MarkerState>>(const []);
  final selectedMarker = ValueNotifier<MarkerState?>(null);
  final isMapLoaded = ValueNotifier<bool>(false);
  final isDataLoading = ValueNotifier<bool>(false);
  final debugHullPolygons = ValueNotifier<bool>(false);
  MapViewState<Object?>? mapViewState;
  MapCameraPosition _cameraPosition = initCameraPosition;
  bool _disposed = false;

  Future<void> loadPostOfficeData() async {
    if (markerList.value.isNotEmpty) return;
    isDataLoading.value = true;
    try {
      await Future<void>.delayed(const Duration(seconds: 1));
      final postOffices = await loadAllPostOffices();
      if (_disposed) return;
      markerList.value = [
        for (final (index, office) in postOffices.indexed)
          MarkerState(
            position: office.position,
            // android-sdk uses PostOffice.hashCode(); an index keeps two
            // identical records apart.
            id: 'postoffice-$index',
            icon: postOfficeIcon,
            extra: office,
            onClick: onMarkerClick,
          ),
      ];
    } catch (_) {
      if (!_disposed) markerList.value = const [];
    } finally {
      if (!_disposed) isDataLoading.value = false;
    }
  }

  void onMarkerClick(MarkerState clicked) => selectedMarker.value = clicked;

  void onMapClick(GeoPoint clicked) => selectedMarker.value = null;

  void onMapLoaded(MapViewState<Object?> state) {
    isMapLoaded.value = true;
    mapViewState?.moveCameraTo(_cameraPosition);
    unawaited(loadPostOfficeData());
  }

  void onInfoClick(PostOffice postOffice) {
    mapViewState?.moveCameraTo(
      MapCameraPosition(position: postOffice.position, zoom: 18, tilt: 30),
      durationMillis: 2000,
    );
  }

  /// クラスターをクリックしたら、クラスター内マーカーの重心へズームインする。
  void onClusterClicked(MarkerCluster cluster) {
    final byId = {for (final marker in markerList.value) marker.id: marker};
    final positions = [
      for (final id in cluster.markerIds)
        if (byId[id] case final marker?) marker.position,
    ];
    if (positions.isEmpty) return;
    final lat =
        positions.fold(0.0, (sum, p) => sum + p.latitude) / positions.length;
    final lng =
        positions.fold(0.0, (sum, p) => sum + p.longitude) / positions.length;
    final currentZoom = mapViewState?.cameraPosition.zoom ?? 10.0;
    mapViewState?.moveCameraTo(
      MapCameraPosition(
        position: GeoPoint.fromLatLong(lat, lng),
        zoom: math.min(currentZoom + 2.0, 18.0),
      ),
      durationMillis: 600,
    );
  }

  void onMapViewChanged(MapViewState<Object?> state) {
    final previous = mapViewState;
    if (previous != null) _cameraPosition = previous.cameraPosition;
    selectedMarker.value = null;
    mapViewState = state;
    isMapLoaded.value = false;
  }

  void dispose() {
    _disposed = true;
    markerList.dispose();
    selectedMarker.dispose();
    isMapLoaded.dispose();
    isDataLoading.dispose();
    debugHullPolygons.dispose();
  }
}
