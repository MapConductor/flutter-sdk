part of '../../main.dart';

const syncLocations =
    <(String, double, double, double, double, double, double, double)>[
      ('Tokyo', 35.62, 139.70, 35.74, 139.84, 35.6812, 139.7671, 12),
      (
        'French Southern and Antarctic Lands',
        -49.5,
        50,
        -37.5,
        77,
        -43.5,
        63.5,
        4,
      ),
      ('Finland', 59.8, 19.1, 70.1, 31.6, 64.95, 25.35, 5),
      ('Iceland', 63.3, -24.5, 66.6, -13.5, 64.95, -19, 6),
      ('Kiribati', -11.5, -174.5, 5, -147, -3.25, -160.75, 4.5),
      ('Oahu Island', 21.25, -158.3, 21.7, -157.65, 21.475, -157.975, 9.5),
    ];

extension CameraSyncPage on DemoState {
  Future<void> syncShapes(BaseMapViewController target) async {
    List<GeoPoint> ring(double a, double b, double x, double y) => [
      GeoPoint.fromLatLong(a, b),
      GeoPoint.fromLatLong(a, y),
      GeoPoint.fromLatLong(x, y),
      GeoPoint.fromLatLong(x, b),
      GeoPoint.fromLatLong(a, b),
    ];
    await target.compositionPolylines([
      for (final loc in syncLocations)
        PolylineState(
          id: loc.$1,
          points: ring(loc.$2, loc.$3, loc.$4, loc.$5),
          strokeColor: Color(0xffff0000),
          strokeWidth: 3,
          geodesic: true,
        ),
    ]);
    await target.compositionPolygons([
      for (final (i, l) in syncLocations.indexed)
        PolygonState(
          id: 'camera_sync_reference_$i',
          points: ring(l.$6 - .5, l.$7 - .5, l.$6 + .5, l.$7 + .5),
          strokeColor: Color(0xff0000ff),
          strokeWidth: 2,
          fillColor: Color(0x1a0000ff),
          zIndex: 1,
          geodesic: false,
        ),
    ]);
  }

  void syncChanged(bool right, MapCameraPosition camera) {
    refresh();
    if (!ready || other == null || right != rightActive) return;
    final target = right ? state : mirror;
    target.moveCameraTo(camera, durationMillis: 0);
  }

  Widget syncPane(bool right, Widget child) => Expanded(
    child: Listener(
      onPointerDown: (_) => rightActive = right,
      child: LayoutBuilder(
        builder: (_, box) {
          final camera = (right ? mirror : state).cameraPosition;
          final pos = camera.position;
          return Stack(
            fit: StackFit.expand,
            children: [
              child,
              Positioned(
                left: 10,
                bottom: 10,
                child: IgnorePointer(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        [
                          right ? 'Synced Camera' : 'Source Camera',
                          'Lat: ${pos.latitude.toStringAsFixed(5)}',
                          'Lng: ${pos.longitude.toStringAsFixed(5)}',
                          'Zoom: ${camera.zoom.toStringAsFixed(2)}',
                          'Tilt: ${camera.tilt.toStringAsFixed(1)}°',
                          'Bearing: ${camera.bearing.toStringAsFixed(1)}°',
                          'Alt: ${pos.altitude.toStringAsFixed(0)} m',
                          'Size: ${box.maxWidth.round()} × ${box.maxHeight.round()} dp',
                        ].join('\n'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
  Widget syncPage(Widget primary) => Column(
    children: [
      SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final l in syncLocations)
                ElevatedButton(
                  onPressed: () {
                    final position = MapCameraPosition(
                      position: GeoPoint.fromLatLong(l.$6, l.$7),
                      zoom: l.$8,
                    );
                    rightActive = null;
                    for (final view in [state, mirror]) {
                      view.moveCameraTo(position, durationMillis: 1000);
                    }
                  },
                  child: Text(l.$1),
                ),
            ],
          ),
        ),
      ),
      Expanded(
        child: LayoutBuilder(
          builder: (_, box) => Flex(
            direction: box.maxHeight > box.maxWidth
                ? Axis.vertical
                : Axis.horizontal,
            children: [
              syncPane(false, primary),
              syncPane(
                true,
                MapViewContainer(
                  state: mirror,
                  onError: fail,
                  onCameraChanged: (p) => syncChanged(true, p),
                  onMapReady: (v) async {
                    await syncShapes(v);
                    other = v;
                    refresh();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
