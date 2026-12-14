part of '../../main.dart';

const cities = {
  'Honolulu': GeoPoint.fromLatLong(21.3099, -157.8581),
  'Tokyo': GeoPoint.fromLatLong(35.6762, 139.6503),
  'London': GeoPoint.fromLatLong(51.5074, -.1278),
  'New York': GeoPoint.fromLatLong(40.7128, -74.006),
  'Sydney': GeoPoint.fromLatLong(-33.9506, 151.1815),
};
const routes = [
  ('Honolulu', 'New York', 0xb300ff00),
  ('Honolulu', 'Sydney', 0xb3b30000),
  ('Tokyo', 'London', 0xb3ff00ff),
  ('Tokyo', 'New York', 0xb30000ff),
  ('Tokyo', 'Honolulu', 0xb3ff591f),
  ('London', 'New York', 0xb3bf0000),
  ('London', 'Sydney', 0xb3ff00ff),
];
const ringColors = [
  0xff111827,
  0xffe74c3c,
  0xffe67e22,
  0xfff1c40f,
  0xff2ecc71,
  0xff3498db,
];
String cityId(String name) => name.toLowerCase().replaceAll(' ', '');
final limitBounds = GeoRectBounds(
  southWest: const GeoPoint.fromLatLong(35.63, 139.70),
  northEast: const GeoPoint.fromLatLong(35.75, 139.85),
);
const station = GeoPoint.fromLatLong(35.681236, 139.767125);
const hawaii = GeoPoint.fromLatLong(21.382314, -157.933097);
GeoRectBounds sortedBounds(GeoPointInterface p, GeoPointInterface q) =>
    GeoRectBounds(
      southWest: GeoPoint.fromLatLong(
        math.min(p.latitude, q.latitude),
        math.min(p.longitude, q.longitude),
      ),
      northEast: GeoPoint.fromLatLong(
        math.max(p.latitude, q.latitude),
        math.max(p.longitude, q.longitude),
      ),
    );

extension CameraPages on DemoState {
  Future<void> tiltPins() async {
    final center = initial(id).position;
    final markers = <MarkerState>[];
    for (int ring = 0; ring < ringColors.length; ring++) {
      final icon = DefaultMarkerIcon(fillColor: Color(ringColors[ring]));
      for (int heading = 0; heading < (ring == 0 ? 1 : 360); heading += 45) {
        markers.add(
          MarkerState(
            id: ring == 0 ? 'tilt-center' : 'tilt-ring$ring-$heading',
            position: ring == 0
                ? center
                : Spherical.computeOffset(
                    origin: center,
                    distance: 60.0 * ring,
                    heading: heading.toDouble(),
                  ),
            icon: icon,
            onClick: (m) {
              m.animate(MarkerAnimation.Bounce);
              unawaited(c.updateMarker(m));
            },
          ),
        );
      }
    }
    await c.compositionMarkers(markers);
  }

  Future<void> flyToPins() async {
    final markers = <MarkerState>[];
    for (final e in cities.entries) {
      final name = cityId(e.key);
      markers.add(
        MarkerState(
          id: '${name}_marker',
          position: e.value,
          icon: ImageIcon(asset: 'assets/$name.webp'),
        ),
      );
    }
    await c.compositionMarkers(markers);
    await routeLines();
  }

  Future<void> routeLines() => c.compositionPolylines([
    for (final (from, to, color) in routes)
      PolylineState(
        id: '${cityId(from)}_to_${cityId(to)}',
        points: [cities[from]!, cities[to]!],
        geodesic: alternate,
        strokeWidth: 3,
        strokeColor: Color(color),
      ),
  ]);
  Future<void> fitMarker() async {
    GeoPointInterface? start;
    await c.compositionMarkers([
      MarkerState(
        id: 'fitbounds_marker',
        position: initial(id).position,
        draggable: true,
        onDragStart: (m) {
          clearBounds?.cancel();
          start = GeoPoint.from(m.position);
        },
        onDrag: (m) {
          if (start == null) return;
          final rect = RectangleState(
            id: 'fitbounds_polygon',
            bounds: sortedBounds(start!, m.position),
            strokeColor: Color(0xffff0000),
            strokeWidth: 2,
            fillColor: Color(0x4dff0000),
          );
          unawaited(c.compositionPolygons([rect.polygon]));
        },
        onDragEnd: (m) {
          if (start == null) return;
          state.fitBounds(sortedBounds(start!, m.position));
          start = null;
          clearBounds = Timer(const Duration(milliseconds: 1500), () {
            if (mounted) unawaited(c.compositionPolygons([]));
          });
        },
      ),
    ]);
  }

  void restrictCamera() => c.setCameraRestriction(
    alternate
        ? null
        : CameraRestriction(bounds: limitBounds, minZoom: 12, maxZoom: 16),
  );
  Future<void> restrictionPage() async {
    restrictCamera();
    await c.compositionPolygons([
      RectangleState(
        id: 'bounds',
        bounds: limitBounds,
        strokeColor: Color(0xffff0000),
        strokeWidth: 3,
        fillColor: Color(0x1aff0000),
      ).polygon,
    ]);
  }

  Widget panel(String title, List<Widget> content) => Card(
    margin: const EdgeInsets.all(12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty)
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          if (error != null) Text(error!, maxLines: 2),
          ...content,
        ],
      ),
    ),
  );
  Widget cameraPanel() {
    switch (id) {
      case 'map-design':
        return panel('Select Map Design...', [
          DropdownButtonFormField<String>(
            decoration: const InputDecoration(labelText: 'Map design'),
            initialValue: google ? 'Normal' : 'OsmBright',
            items: [
              for (final label in (google ? googleMapDesigns : mapDesigns).keys)
                DropdownMenuItem(value: label, child: Text(label)),
            ],
            onChanged: (label) {
              if (label == null) return;
              final target = state;
              if (target is GoogleMapViewState) {
                target.mapDesignType = googleMapDesigns[label]!;
              } else if (target is MapLibreViewState) {
                target.mapDesignType = widget.local
                    ? localStyle(true)
                    : mapDesigns[label]!;
              }
              message(label);
            },
          ),
        ]);
      case 'tilt-map':
        return panel('', [
          Text('tilt: ${tilt.toStringAsFixed(2)}'),
          Slider(
            key: const ValueKey('tilt'),
            value: tilt,
            min: -89,
            max: 89,
            onChanged: (v) {
              tilt = v;
              refresh();
              state.moveCameraTo(state.cameraPosition.copy(tilt: v));
            },
          ),
        ]);
      case 'map-fitBounds':
        return panel('Fit Bounds', [
          const Text('マーカーをドラッグして範囲を指定し、ドロップすると fitBounds で地図が移動します。'),
        ]);
      case 'map-flyTo':
        return panel('Fly To Controls', [
          Row(
            children: [
              Switch(
                value: alternate,
                onChanged: (v) => run(() async {
                  alternate = v;
                  await routeLines();
                }),
              ),
              const Text('geodesic'),
            ],
          ),
          Wrap(
            children: [
              for (final name in [
                'Sydney',
                'Honolulu',
                'Tokyo',
                'London',
                'New York',
              ])
                TextButton(
                  onPressed: () => state.moveCameraTo(
                    MapCameraPosition(
                      position: cities[name]!,
                      zoom: 10,
                      tilt: 0,
                      bearing: 0,
                    ),
                    durationMillis: 1500,
                  ),
                  child: Text(name),
                ),
            ],
          ),
        ]);
      case 'camera-restriction':
        return panel('', [
          Row(
            children: [
              const Text('restriction'),
              Switch(
                value: !alternate,
                onChanged: (v) {
                  alternate = !v;
                  restrictCamera();
                  refresh();
                },
              ),
            ],
          ),
          Wrap(
            children: [
              for (final (label, point, z) in [
                (
                  'Move outside',
                  const GeoPoint.fromLatLong(36.20, 140.40),
                  state.cameraPosition.zoom,
                ),
                ('Zoom > max', station, 20.0),
                ('Zoom < min', station, 8.0),
                ('Reset', station, 14.0),
              ])
                TextButton(
                  onPressed: () => state.moveCameraTo(
                    MapCameraPosition(position: point, zoom: z),
                  ),
                  child: Text(label),
                ),
            ],
          ),
          Text(status),
          const Text('limits lat 35.63..35.75 lng 139.70..139.85 zoom 12..16'),
        ]);
      case 'map-visibleregion':
        final region = state.cameraPosition.visibleRegion;
        String pos(GeoPointInterface? p) => p == null
            ? 'Unavailable'
            : '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';
        return panel('Visible Region', [
          Text('Near Left: ${pos(region?.nearLeft)}'),
          Text('Near Right: ${pos(region?.nearRight)}'),
          Text('Far Left: ${pos(region?.farLeft)}'),
          Text('Far Right: ${pos(region?.farRight)}'),
          Text(status),
        ]);
      case 'map-projected':
        final system = controller?.holder.coordinateSystem;
        return panel('Projected Coordinates', [
          const Text('Tap the map to project the tapped point.'),
          const Text(
            'Markers: red T = tapped, blue P = back from the projected point.',
          ),
          Text(
            'Coordinate system: ${system?.code ?? "Unavailable"} (${system?.unit ?? ""})',
          ),
          Text(projectionLines('Center', state.cameraPosition.position)),
          Text(projectionLines('Tapped', tappedPoint)),
        ]);
      default:
        return const SizedBox.shrink();
    }
  }
}

final mapDesigns = {
  'DemoTiles': MapLibreDesign.DemoTiles,
  'MapTilerBasicEn': MapLibreDesign.MapTilerBasicEn,
  'MapTilerBasicJa': MapLibreDesign.MapTilerBasicJa,
  'MapTilerTonerEn': MapLibreDesign.MapTilerTonerEn,
  'MapTilerTonerJa': MapLibreDesign.MapTilerTonerJa,
  'OsmBright': MapLibreDesign.OsmBright,
  'OsmBrightEn': MapLibreDesign.OsmBrightEn,
  'OsmBrightJa': MapLibreDesign.OsmBrightJa,
  'OpenMapTiles': MapLibreDesign.OpenMapTiles,
};
final googleMapDesigns = {
  'Normal': GoogleMapDesign.Normal,
  'Satellite': GoogleMapDesign.Satellite,
  'Hybrid': GoogleMapDesign.Hybrid,
  'Terrain': GoogleMapDesign.Terrain,
  'None': GoogleMapDesign.None,
};
const cameraPages = {
  'map-flyTo',
  'map-fitBounds',
  'tilt-map',
  'camera-restriction',
  'map-design',
  'map-visibleregion',
  'map-projected',
};

extension ProjectionPage on DemoState {
  Future<void> dropProjection(GeoPoint point) async {
    tappedPoint = point;
    final version = ++projectionSequence;
    final projected = c.holder.toProjectedPoint(point);
    final back = projected == null
        ? null
        : c.holder.fromProjectedPoint(projected);
    final tappedIcon = DefaultMarkerIcon(
      fillColor: Color(0xffe53935),
      label: 'T',
    );
    final backIcon = DefaultMarkerIcon(
      fillColor: Color(0xff1e88e5),
      label: 'P',
      iconSize: 28,
    );
    if (!mounted || version != projectionSequence) return;
    await c.compositionMarkers([
      MarkerState(
        id: 'tapped-$version',
        position: point,
        icon: tappedIcon,
        animation: MarkerAnimation.Drop,
      ),
      if (back != null)
        MarkerState(
          id: 'back-$version',
          position: back,
          icon: backIcon,
          animation: MarkerAnimation.Drop,
          zIndex: 1,
        ),
    ]);
    refresh();
  }

  String projectionLines(String label, GeoPointInterface? point) {
    final projected = point == null
        ? null
        : controller?.holder.toProjectedPoint(point);
    final back = projected == null
        ? null
        : c.holder.fromProjectedPoint(projected);
    String pos(GeoPointInterface? p) => p == null
        ? 'Unavailable'
        : '${p.latitude.toStringAsFixed(6)},${p.longitude.toStringAsFixed(6)}';
    final coords = projected == null
        ? 'Unavailable'
        : 'x=${projected.x.toStringAsFixed(2)}, y=${projected.y.toStringAsFixed(2)}';
    final error = point == null || back == null
        ? ''
        : ' (error ${Spherical.computeDistanceBetween(point, back).toStringAsFixed(3)} m)';
    return '$label: ${pos(point)}\n  Projected: $coords\n  Back: ${pos(back)}$error';
  }
}
