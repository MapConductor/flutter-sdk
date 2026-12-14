part of 'main.dart';

/// android example-app の `SelectedProviderStore`。直近に選んだ地図プロバイダ。
/// ページをまたいで引き継ぐための入れ物で、永続化しない（アプリを再起動したら既定へ戻る）。
///
/// `--dart-define=MAP_PROVIDER=googlemap` starts on Google Maps (the
/// integration test uses it).
abstract final class SelectedProviderStore {
  static String _key = const String.fromEnvironment(
    'MAP_PROVIDER',
    defaultValue: 'maplibre',
  ).toLowerCase();

  /// 直近に選ばれたプロバイダのキー。
  static String get key => _key;

  static void remember(String key) => _key = key;
}

/// android example-app の `IconItem`（プロバイダの選択肢）。
class ProviderItem {
  const ProviderItem(this.key, this.label, this.asset);
  final String key, label, asset;
}

const providerItems = [
  ProviderItem('maplibre', 'MapLibre', 'assets/maplibre_logo.webp'),
  ProviderItem('googlemap', 'Google Map', 'assets/google_maps_logo.webp'),
];

bool get usesGoogleMaps => SelectedProviderStore.key == 'googlemap';

/// The state of the selected provider, as android example-app's
/// `DefaultMapViewItems` remembers one per provider.
MapViewState<Object?> providerViewState({
  required String id,
  required MapCameraPosition camera,
  required MapLibreMapDesignTypeInterface maplibreDesign,
  String? provider,
}) => (provider ?? SelectedProviderStore.key) == 'googlemap'
    ? GoogleMapViewState(
        id: id,
        initialCameraPosition: camera,
        mapDesignType: GoogleMapDesign.Normal,
      )
    : MapLibreViewState(
        id: id,
        initialCameraPosition: camera,
        mapDesignType: maplibreDesign,
      );

/// android example-app の `MapViewContainer`: the provider's map view for
/// [state]. Every provider takes the same arguments, so there is no branch
/// beyond picking the view.
class MapViewContainer extends StatelessWidget {
  const MapViewContainer({
    super.key,
    required this.state,
    this.onMapReady,
    this.onError,
    this.onCameraChanged,
    this.content,
  });

  final MapViewState<Object?> state;
  final FutureOr<void> Function(BaseMapViewController)? onMapReady;
  final void Function(Object, StackTrace)? onError;
  final void Function(MapCameraPosition)? onCameraChanged;
  final void Function(MapViewScope)? content;

  @override
  Widget build(BuildContext context) => switch (state) {
    final GoogleMapViewState state => GoogleMapView(
      state: state,
      onMapReady: onMapReady,
      onError: onError,
      onCameraChanged: onCameraChanged,
      content: content,
    ),
    final MapLibreViewState state => MapLibreMapView(
      state: state,
      onMapReady: onMapReady,
      onError: onError,
      onCameraChanged: onCameraChanged,
      content: content,
    ),
    _ => throw ArgumentError.value(state, 'state', 'Unknown provider'),
  };
}

/// What the sample needs from a provider beyond the core controller: the
/// asynchronous projection and the marker controller, whose Dart names are
/// per provider.
extension DemoMapController on BaseMapViewController {
  bool get isGoogleMaps => this is GoogleMapViewController;

  Future<Offset> screenOffset(GeoPointInterface point) => switch (this) {
    final MapLibreViewController c => c.holder.toScreenOffsetAsync(point),
    final GoogleMapViewController c => c.holder.toScreenOffsetAsync(point),
    _ => throw UnsupportedError('$runtimeType'),
  };

  Future<VisibleRegion> visibleRegionAsync() => switch (this) {
    final MapLibreViewController c => c.holder.visibleRegion(),
    final GoogleMapViewController c => c.holder.visibleRegion(),
    _ => throw UnsupportedError('$runtimeType'),
  };

  MarkerEntityInterface<Object?>? markerEntity(String id) => switch (this) {
    final MapLibreViewController c => c.markers.getEntity(id),
    final GoogleMapViewController c => c.markerController.getEntity(id),
    _ => null,
  };

  Future<void> moveCameraNow(MapCameraPosition position) => switch (this) {
    final MapLibreViewController c => c.handleMoveCamera(position),
    final GoogleMapViewController c => c.handleMoveCamera(position),
    _ => Future.sync(() => moveCamera(position)),
  };

  int get markerCount => switch (this) {
    final MapLibreViewController c => c.markers.allEntities().length,
    final GoogleMapViewController c => c.markerController.allEntities().length,
    _ => 0,
  };

  /// The map's size in logical pixels.
  Size? get viewSize => switch (this) {
    final MapLibreViewController c => c.holder.size,
    final GoogleMapViewController c => c.holder.size,
    _ => null,
  };

  Future<MapCameraPosition?> syncCameraNow() => switch (this) {
    final MapLibreViewController c => c.syncCamera(),
    final GoogleMapViewController c => c.syncCamera(),
    _ => Future.value(),
  };

  /// Runs the provider's tap cascade for a tap at [pixel] (logical pixels).
  Future<void> tapPixel(math.Point<double> pixel) async {
    switch (this) {
      case final MapLibreViewController c:
        await c.tap(pixel, await c.map.toLatLng(pixel));
      case final GoogleMapViewController c:
        final at = await c.holder.fromScreenOffset(Offset(pixel.x, pixel.y));
        if (at != null) await c.tap(pixel, at);
    }
  }

  /// Runs the provider's tap cascade for a tap on [point].
  Future<void> tapAt(GeoPoint point) async {
    final pixel = await screenOffset(point);
    switch (this) {
      case final MapLibreViewController c:
        await c.tap(math.Point(pixel.dx, pixel.dy), mapLibreLatLng(point));
      case final GoogleMapViewController c:
        await c.tap(math.Point(pixel.dx, pixel.dy), point);
    }
  }
}
